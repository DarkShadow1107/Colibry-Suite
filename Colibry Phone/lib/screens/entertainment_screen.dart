import 'package:flutter/material.dart';
import 'mini_games_screen.dart';
import 'tetris_screen.dart';
import 'space_shooter_screen.dart';
import 'flappy_bird_screen.dart';
import 'game_2048_screen.dart';
import '../services/theme_colors.dart';

class EntertainmentScreen extends StatelessWidget {
  const EntertainmentScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final games = [
      _GameItem(
        title: 'Tetris',
        subtitle: 'Block puzzle',
        icon: Icons.casino_rounded,
        color: colors.accent,
        builder: (_) => const TetrisScreen(),
      ),
      _GameItem(
        title: 'Noughts',
        subtitle: 'Tic-tac-toe',
        icon: Icons.grid_view_rounded,
        color: colors.favorite,
        builder: (_) => const TicTacToeGameScreen(),
      ),
      _GameItem(
        title: 'Memory',
        subtitle: 'Match pairs',
        icon: Icons.psychology_rounded,
        color: colors.accent,
        builder: (_) => const MemoryMatchGameScreen(),
      ),
      _GameItem(
        title: 'Reflex',
        subtitle: 'Speed taps',
        icon: Icons.flash_on_rounded,
        color: colors.destructive,
        builder: (_) => const ReflexGameScreen(),
      ),
      _GameItem(
        title: 'Space Orbit',
        subtitle: 'Arcade shooter',
        icon: Icons.shield_rounded,
        color: Colors.cyanAccent,
        builder: (_) => const SpaceShooterScreen(),
      ),
      _GameItem(
        title: 'Flappy Jet',
        subtitle: 'Sky runner',
        icon: Icons.airplanemode_active_rounded,
        color: Colors.amberAccent,
        builder: (_) => const FlappyBirdScreen(),
      ),
      _GameItem(
        title: '2048',
        subtitle: 'Merge tiles',
        icon: Icons.auto_fix_high_rounded,
        color: colors.favorite,
        builder: (_) => const Game2048Screen(),
      ),
    ];

    return Scaffold(
      backgroundColor: colors.scaffold,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 60, 24, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Games',
                    style: TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.bold,
                      color: colors.textPrimary,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Pick a game to play',
                    style: TextStyle(fontSize: 15, color: colors.textSecondary),
                  ),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            sliver: SliverGrid(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 0.95,
              ),
              delegate: SliverChildBuilderDelegate(
                (context, index) => _GameCard(
                  item: games[index],
                  onTap: () => _openGame(context, games[index].builder),
                ),
                childCount: games.length,
              ),
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 40)),
        ],
      ),
    );
  }

  void _openGame(BuildContext context, WidgetBuilder builder) {
    Navigator.push(
      context,
      PageRouteBuilder(
        pageBuilder:
            (context, animation, secondaryAnimation) => builder(context),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 1),
              end: Offset.zero,
            ).animate(
              CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
            ),
            child: child,
          );
        },
        transitionDuration: const Duration(milliseconds: 300),
      ),
    );
  }
}

class _GameItem {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final WidgetBuilder builder;

  const _GameItem({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.builder,
  });
}

class _GameCard extends StatelessWidget {
  final _GameItem item;
  final VoidCallback onTap;

  const _GameCard({required this.item, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: colors.divider),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: item.color.withAlpha(28),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: item.color.withAlpha(70)),
              ),
              child: Icon(item.icon, size: 26, color: item.color),
            ),
            const Spacer(),
            Text(
              item.title,
              style: TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.w800,
                color: colors.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              item.subtitle,
              style: TextStyle(fontSize: 13, color: colors.textSecondary),
            ),
            const SizedBox(height: 14),
            Align(
              alignment: Alignment.centerRight,
              child: Icon(
                Icons.play_circle_fill_rounded,
                color: item.color,
                size: 26,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
