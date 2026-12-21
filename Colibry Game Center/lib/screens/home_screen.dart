import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:zenith_ui/zenith_ui.dart';

import '../models/game_definition.dart';
import '../services/game_stats_service.dart';
import '../ui/game_widgets.dart';
import 'game_screen.dart';

class GameCenterHome extends StatefulWidget {
  const GameCenterHome({super.key});

  @override
  State<GameCenterHome> createState() => _GameCenterHomeState();
}

class _GameCenterHomeState extends State<GameCenterHome>
    with WidgetsBindingObserver {
  final _searchController = TextEditingController();
  String _category = 'All';
  int _tab = 0;
  bool _searching = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _searchController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) setState(() {});
  }

  List<GameDefinition> get _filteredGames {
    final query = _searchController.text.trim().toLowerCase();
    return gameCatalog.where((game) {
      final matchesCategory =
          _category == 'All' ||
          _category == _categoryName(game.category) ||
          (_category == 'Favorites' && gameStats.isFavorite(game.storageKey)) ||
          (_category == 'Unplayed' && gameStats.played(game.storageKey) == 0);
      final matchesQuery =
          query.isEmpty ||
          '${game.title} ${game.tagline}'.toLowerCase().contains(query);
      return matchesCategory && matchesQuery;
    }).toList();
  }

  String _categoryName(GameCategory category) => switch (category) {
    GameCategory.arcade => 'Arcade',
    GameCategory.puzzle => 'Puzzle',
    GameCategory.quick => 'Quick',
  };

  void _openGame(GameDefinition game) {
    Navigator.of(context)
        .push(
          MaterialPageRoute<void>(builder: (_) => GameScreen(definition: game)),
        )
        .then((_) async {
          await gameStats.flush();
          if (mounted) setState(() {});
        });
  }

  void _openRandomGame() {
    final games = _filteredGames;
    if (games.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No games match the current filters.')),
      );
      return;
    }
    _openGame(games[math.Random().nextInt(games.length)]);
  }

  Future<void> _toggleFavorite(GameDefinition game) async {
    try {
      await gameStats.toggleFavorite(game.storageKey);
      if (mounted) setState(() {});
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not save favorite games.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedGradientBg(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: _tab == 0 ? _buildGames(context) : _buildStats(context),
        ),
        bottomNavigationBar: _buildBottomNavigation(context),
      ),
    );
  }

  Widget _buildGames(BuildContext context) {
    final colors = context.watch<ThemeController>().theme;
    final games = _filteredGames;
    final catalog = {for (final game in gameCatalog) game.storageKey: game};
    final recent = gameStats.recent.map((id) => catalog[id]).nonNulls.toList();
    return CustomScrollView(
      physics: const BouncingScrollPhysics(),
      slivers: [
        SliverToBoxAdapter(child: _buildHeader(colors)),
        SliverToBoxAdapter(child: _buildHero(colors)),
        if (recent.isNotEmpty && !_searching && _category == 'All')
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Recently played', style: GlassTextStyles.titleSmall),
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final game in recent)
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ActionChip(
                              avatar: Icon(
                                game.icon,
                                size: 18,
                                color: game.accent,
                              ),
                              label: Text(game.title),
                              onPressed: () => _openGame(game),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        SliverToBoxAdapter(child: _buildFilters(colors)),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          sliver:
              games.isEmpty
                  ? SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 50),
                      child: Column(
                        children: [
                          EmptyGameState(
                            title: 'No games found',
                            body:
                                'Try another search or reset the category filter.',
                            accent: colors.secondary,
                          ),
                          const SizedBox(height: 12),
                          OutlinedButton(
                            onPressed:
                                () => setState(() {
                                  _searchController.clear();
                                  _category = 'All';
                                }),
                            child: const Text('Clear filters'),
                          ),
                        ],
                      ),
                    ),
                  )
                  : SliverLayoutBuilder(
                    builder: (context, constraints) {
                      final columns =
                          constraints.crossAxisExtent > 760
                              ? 3
                              : constraints.crossAxisExtent > 440
                              ? 2
                              : 1;
                      return SliverGrid(
                        delegate: SliverChildBuilderDelegate(
                          (context, index) => _GameCard(
                            game: games[index],
                            onTap: () => _openGame(games[index]),
                            onFavorite: () => _toggleFavorite(games[index]),
                          ),
                          childCount: games.length,
                        ),
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: columns,
                          mainAxisSpacing: 12,
                          crossAxisSpacing: 12,
                          mainAxisExtent: columns == 1 ? 134 : 168,
                        ),
                      );
                    },
                  ),
        ),
      ],
    );
  }

  Widget _buildHeader(ZenithThemeColors colors) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                colors: [colors.primary, colors.secondary],
              ),
              boxShadow: [
                BoxShadow(
                  color: colors.secondary.withValues(alpha: 0.3),
                  blurRadius: 20,
                ),
              ],
            ),
            child: const Icon(
              Icons.sports_esports_rounded,
              color: Colors.white,
              size: 23,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'COLIBRY GAME CENTER',
                  style: GlassTextStyles.titleSmall.copyWith(
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.8,
                  ),
                ),
                Text(
                  'OFFLINE ARCADE  ·  0.96 BETA',
                  style: GlassTextStyles.labelSmall.copyWith(
                    color: colors.secondary,
                  ),
                ),
              ],
            ),
          ),
          _HeaderButton(
            icon: _searching ? Icons.close_rounded : Icons.search_rounded,
            onTap: () {
              setState(() {
                _searching = !_searching;
                if (!_searching) _searchController.clear();
              });
            },
          ),
          const SizedBox(width: 8),
          _HeaderButton(
            icon: Icons.tune_rounded,
            onTap: () => _showSettings(context),
          ),
        ],
      ),
    );
  }

  Widget _buildHero(ZenithThemeColors colors) {
    final today = DateTime.now();
    final day =
        DateTime.utc(
          today.year,
          today.month,
          today.day,
        ).difference(DateTime.utc(2025)).inDays;
    final featured = gameCatalog[day % gameCatalog.length];
    final catalog = {for (final game in gameCatalog) game.storageKey: game};
    final recentGames = gameStats.recent.map((id) => catalog[id]).nonNulls.toList();
    final lastPlayed = recentGames.isEmpty ? null : recentGames.first;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
      child: GamePanel(
        padding: const EdgeInsets.all(20),
        color: colors.primary.withValues(alpha: 0.12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'DAILY PICK',
                        style: GlassTextStyles.labelSmall.copyWith(
                          color: colors.secondary,
                        ),
                      ),
                      const SizedBox(height: 7),
                      Text(
                        featured.title,
                        style: GlassTextStyles.titleMedium.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(featured.tagline, style: GlassTextStyles.bodyMedium),
                    ],
                  ),
                ),
                Icon(featured.icon, color: featured.accent, size: 46),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: GameAction(
                    label: 'Play ${featured.title}',
                    icon: Icons.play_arrow_rounded,
                    onPressed: () => _openGame(featured),
                    accent: colors.secondary,
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  width: 48,
                  child: Tooltip(
                    message: 'Random game from current filters',
                    child: GameAction(
                      label: '',
                      icon: Icons.shuffle_rounded,
                      onPressed: _openRandomGame,
                      accent: colors.tertiary,
                      filled: false,
                    ),
                  ),
                ),
              ],
            ),
            if (lastPlayed != null) ...[
              const SizedBox(height: 4),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => _openGame(lastPlayed),
                  icon: const Icon(Icons.history_rounded, size: 16),
                  label: Text('Continue ${lastPlayed.title}'),
                  style: TextButton.styleFrom(
                    foregroundColor: colors.secondary,
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    visualDensity: VisualDensity.compact,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildFilters(ZenithThemeColors colors) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
      child: Column(
        children: [
          if (_searching) ...[
            TextField(
              controller: _searchController,
              autofocus: true,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'Search the collection',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => setState(() => _searchController.clear()),
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final label in const [
                  'All',
                  'Favorites',
                  'Arcade',
                  'Puzzle',
                  'Quick',
                  'Unplayed',
                ]) ...[
                  GameChip(
                    label: label,
                    selected: _category == label,
                    accent: colors.secondary,
                    onTap: () => setState(() => _category = label),
                  ),
                  const SizedBox(width: 8),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStats(BuildContext context) {
    final colors = context.watch<ThemeController>().theme;
    final totalPlays = gameCatalog.fold<int>(
      0,
      (sum, game) => sum + gameStats.played(game.storageKey),
    );
    final gamesTried =
        gameCatalog
            .where((game) => gameStats.played(game.storageKey) > 0)
            .length;
    return CustomScrollView(
      physics: const BouncingScrollPhysics(),
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'RUN LOG',
                    style: GlassTextStyles.titleMedium.copyWith(
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1,
                    ),
                  ),
                ),
                Text(
                  '0.96 BETA',
                  style: GlassTextStyles.labelSmall.copyWith(
                    color: colors.secondary,
                  ),
                ),
              ],
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: GameStatRow(
              children: [
                GameStat(
                  label: 'Total plays',
                  value: '$totalPlays',
                  accent: colors.secondary,
                ),
                GameStat(
                  label: 'Games tried',
                  value: '$gamesTried/${gameCatalog.length}',
                  accent: colors.tertiary,
                ),
                GameStat(
                  label: 'Collection',
                  value: '${gameCatalog.length} games',
                  accent: colors.primary,
                ),
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
          sliver: SliverList.builder(
            itemCount: gameCatalog.length,
            itemBuilder: (context, index) {
              final game = gameCatalog[index];
              final best = gameStats.best(game.storageKey);
              final played = gameStats.played(game.storageKey);
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: GamePanel(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 11,
                  ),
                  radius: 16,
                  child: Row(
                    children: [
                      Icon(game.icon, color: game.accent, size: 22),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          game.title,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                      Text('$played runs', style: GlassTextStyles.bodySmall),
                      const SizedBox(width: 16),
                      Text(
                        best == 0 ? '—' : '$best',
                        style: TextStyle(
                          color: game.accent,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildBottomNavigation(BuildContext context) {
    final colors = context.watch<ThemeController>().theme;
    return NavigationBar(
      selectedIndex: _tab,
      onDestinationSelected: (index) => setState(() => _tab = index),
      backgroundColor: colors.backgroundCard.withValues(alpha: 0.84),
      indicatorColor: colors.secondary.withValues(alpha: 0.18),
      destinations: const [
        NavigationDestination(
          icon: Icon(Icons.grid_view_rounded),
          label: 'Games',
        ),
        NavigationDestination(
          icon: Icon(Icons.bar_chart_rounded),
          label: 'Run log',
        ),
      ],
    );
  }

  Future<void> _showSettings(BuildContext context) async {
    final controller = context.read<ThemeController>();
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => _SettingsSheet(controller: controller),
    );
    if (mounted) setState(() {});
  }
}

class _GameCard extends StatelessWidget {
  final GameDefinition game;
  final VoidCallback onTap;
  final VoidCallback onFavorite;

  const _GameCard({
    required this.game,
    required this.onTap,
    required this.onFavorite,
  });

  @override
  Widget build(BuildContext context) {
    final favorite = gameStats.isFavorite(game.storageKey);
    return InkWell(
      borderRadius: BorderRadius.circular(22),
      onTap: onTap,
      child: GamePanel(
        padding: const EdgeInsets.all(16),
        color: game.accent.withValues(alpha: 0.07),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: game.accent.withValues(alpha: 0.17),
                borderRadius: BorderRadius.circular(15),
                border: Border.all(color: game.accent.withValues(alpha: 0.45)),
              ),
              child: Icon(game.icon, color: game.accent, size: 24),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          game.title,
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 16,
                          ),
                        ),
                      ),
                      if (game.ported)
                        _MiniTag(label: 'CLASSIC', color: game.accent),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    game.tagline,
                    style: TextStyle(
                      color: game.accent,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 7),
                  Text(
                    game.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: GlassTextStyles.bodySmall,
                  ),
                  const SizedBox(height: 9),
                  Row(
                    children: [
                      Text(
                        game.difficulty.toUpperCase(),
                        style: GlassTextStyles.labelSmall.copyWith(fontSize: 9),
                      ),
                      const Spacer(),
                      Text(
                        'BEST ${gameStats.best(game.storageKey) == 0 ? '—' : gameStats.best(game.storageKey)}',
                        style: TextStyle(
                          color: game.accent,
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        Icons.arrow_forward_rounded,
                        color: game.accent,
                        size: 15,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: favorite ? 'Remove favorite' : 'Add to favorites',
              onPressed: onFavorite,
              icon: Icon(
                favorite ? Icons.star_rounded : Icons.star_border_rounded,
                color: game.accent,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniTag extends StatelessWidget {
  final String label;
  final Color color;

  const _MiniTag({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 8,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}

class _HeaderButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _HeaderButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.07),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 40,
          height: 40,
          child: Icon(icon, size: 19, color: Colors.white70),
        ),
      ),
    );
  }
}

class _SettingsSheet extends StatelessWidget {
  final ThemeController controller;

  const _SettingsSheet({required this.controller});

  @override
  Widget build(BuildContext context) {
    final colors = controller.theme;
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      decoration: BoxDecoration(
        color: colors.backgroundCard,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        border: Border.all(color: Colors.white12),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'CENTER SETTINGS',
            style: GlassTextStyles.labelSmall.copyWith(color: colors.secondary),
          ),
          const SizedBox(height: 12),
          Text('Theme', style: GlassTextStyles.titleSmall),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var index = 0; index < controller.themeNames.length; index++)
                GameChip(
                  label: controller.themeNames[index],
                  selected: controller.themeIndex == index,
                  accent: colors.secondary,
                  onTap: () {
                    controller.setThemeIndex(index);
                    Navigator.of(context).pop();
                  },
                ),
            ],
          ),
          const SizedBox(height: 16),
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            title: const Text('Reduce motion'),
            subtitle: const Text(
              'Use still backgrounds and calmer transitions.',
            ),
            value: controller.reduceMotion,
            onChanged: controller.setReduceMotion,
          ),
          const SizedBox(height: 8),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              Icons.support_agent_outlined,
              color: colors.secondary,
            ),
            title: const Text('Help & Feedback'),
            subtitle: const Text(
              'Get help with games, scores, or accessibility',
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap:
                () => ZenithSupportSheet.show(
                  context,
                  profile: ZenithSupportProfiles.gameCenter,
                ),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.privacy_tip_outlined, color: colors.secondary),
            title: const Text('Privacy Policy'),
            subtitle: const Text('Offline scores, settings, and device access'),
            trailing: const Icon(Icons.chevron_right),
            onTap:
                () => Navigator.of(context).push<void>(
                  MaterialPageRoute<void>(
                    builder:
                        (_) => const ZenithLegalDocumentScreen(
                          profile: ZenithSupportProfiles.gameCenter,
                          document: ZenithLegalDocument.privacy,
                        ),
                  ),
                ),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.description_outlined, color: colors.secondary),
            title: const Text('Terms of Use'),
            subtitle: const Text(
              'Offline play, scores, and accessibility limits',
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap:
                () => Navigator.of(context).push<void>(
                  MaterialPageRoute<void>(
                    builder:
                        (_) => const ZenithLegalDocumentScreen(
                          profile: ZenithSupportProfiles.gameCenter,
                          document: ZenithLegalDocument.terms,
                        ),
                  ),
                ),
          ),
        ],
      ),
    );
  }
}
