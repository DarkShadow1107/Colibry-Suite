import 'package:flutter/material.dart';

enum GameId {
  tetris,
  noughts,
  memory,
  reflex,
  spaceOrbit,
  flappyJet,
  tile2048,
  minesweeper,
  connectFour,
  simonPulse,
  colorRush,
}

enum GameCategory { arcade, puzzle, quick }

class GameDefinition {
  final GameId id;
  final String title;
  final String tagline;
  final String description;
  final GameCategory category;
  final IconData icon;
  final Color accent;
  final String difficulty;
  final bool ported;

  const GameDefinition({
    required this.id,
    required this.title,
    required this.tagline,
    required this.description,
    required this.category,
    required this.icon,
    required this.accent,
    required this.difficulty,
    this.ported = false,
  });

  String get storageKey => id.name;
}

const List<GameDefinition> gameCatalog = [
  GameDefinition(
    id: GameId.tetris,
    title: 'Tetris',
    tagline: 'Stack. Clear. Repeat.',
    description: 'Classic falling blocks with a ghost piece and next queue.',
    category: GameCategory.arcade,
    icon: Icons.grid_view_rounded,
    accent: Color(0xFF00E5FF),
    difficulty: 'Endless',
    ported: true,
  ),
  GameDefinition(
    id: GameId.noughts,
    title: 'Noughts',
    tagline: 'Outthink the grid.',
    description: 'Tic-tac-toe with smart CPU play or pass-and-play.',
    category: GameCategory.quick,
    icon: Icons.close_rounded,
    accent: Color(0xFFFF2E93),
    difficulty: 'Quick',
    ported: true,
  ),
  GameDefinition(
    id: GameId.memory,
    title: 'Memory Match',
    tagline: 'Find the pairs.',
    description:
        'Flip, remember, and clear the board in as few moves as possible.',
    category: GameCategory.puzzle,
    icon: Icons.psychology_rounded,
    accent: Color(0xFFFFCC00),
    difficulty: 'Focus',
    ported: true,
  ),
  GameDefinition(
    id: GameId.reflex,
    title: 'Reflex',
    tagline: 'Tap before time runs out.',
    description: 'Build a combo by chasing targets and avoiding bombs.',
    category: GameCategory.quick,
    icon: Icons.touch_app_rounded,
    accent: Color(0xFF80FF00),
    difficulty: '30 sec',
    ported: true,
  ),
  GameDefinition(
    id: GameId.spaceOrbit,
    title: 'Space Orbit',
    tagline: 'Defend the orbit.',
    description:
        'Drag your ship, fire at incoming drones, and survive the wave.',
    category: GameCategory.arcade,
    icon: Icons.rocket_launch_rounded,
    accent: Color(0xFF8A2BE2),
    difficulty: 'Arcade',
    ported: true,
  ),
  GameDefinition(
    id: GameId.flappyJet,
    title: 'Flappy Jet',
    tagline: 'Thread the skyline.',
    description: 'One-touch flight through gates that get tighter and faster.',
    category: GameCategory.arcade,
    icon: Icons.flight_takeoff_rounded,
    accent: Color(0xFFFFA500),
    difficulty: 'Endless',
    ported: true,
  ),
  GameDefinition(
    id: GameId.tile2048,
    title: '2048',
    tagline: 'Merge your way up.',
    description: 'Slide matching tiles, use undo wisely, and reach the summit.',
    category: GameCategory.puzzle,
    icon: Icons.looks_two_rounded,
    accent: Color(0xFFFF007F),
    difficulty: 'Strategy',
    ported: true,
  ),
  GameDefinition(
    id: GameId.minesweeper,
    title: 'Minesweeper',
    tagline: 'Read the field.',
    description:
        'Reveal safe cells, mark mines, and clear the board efficiently.',
    category: GameCategory.puzzle,
    icon: Icons.brightness_5_rounded,
    accent: Color(0xFF00FF88),
    difficulty: 'Logic',
  ),
  GameDefinition(
    id: GameId.connectFour,
    title: 'Connect Four',
    tagline: 'Four in a row.',
    description: 'Drop discs, create traps, and block the tactical CPU.',
    category: GameCategory.quick,
    icon: Icons.circle_rounded,
    accent: Color(0xFF1E88E5),
    difficulty: 'Tactical',
  ),
  GameDefinition(
    id: GameId.simonPulse,
    title: 'Simon Pulse',
    tagline: 'Remember the rhythm.',
    description: 'Repeat an expanding sequence of light and sound-free pulses.',
    category: GameCategory.quick,
    icon: Icons.lightbulb_rounded,
    accent: Color(0xFFFFCC00),
    difficulty: 'Memory',
  ),
  GameDefinition(
    id: GameId.colorRush,
    title: 'Color Rush',
    tagline: 'Trust the color, not the word.',
    description:
        'Choose the ink color under pressure and keep the combo alive.',
    category: GameCategory.quick,
    icon: Icons.palette_rounded,
    accent: Color(0xFF00FFE0),
    difficulty: '30 sec',
  ),
];

GameDefinition gameById(GameId id) =>
    gameCatalog.firstWhere((game) => game.id == id);
