import 'package:flutter/material.dart';

import '../games/bonus_games.dart';
import '../games/ported_games.dart';
import '../models/game_definition.dart';
import '../ui/game_widgets.dart';

class GameScreen extends StatelessWidget {
  final GameDefinition definition;

  const GameScreen({super.key, required this.definition});

  @override
  Widget build(BuildContext context) {
    return switch (definition.id) {
      GameId.tetris => TetrisGame(definition: definition),
      GameId.noughts => NoughtsGame(definition: definition),
      GameId.memory => MemoryMatchGame(definition: definition),
      GameId.reflex => ReflexGame(definition: definition),
      GameId.spaceOrbit => SpaceOrbitGame(definition: definition),
      GameId.flappyJet => FlappyJetGame(definition: definition),
      GameId.tile2048 => Tile2048Game(definition: definition),
      GameId.minesweeper => MinesweeperGame(definition: definition),
      GameId.connectFour => ConnectFourGame(definition: definition),
      GameId.simonPulse => SimonPulseGame(definition: definition),
      GameId.colorRush => ColorRushGame(definition: definition),
    };
  }
}

class GameScaffold extends StatelessWidget {
  final GameDefinition definition;
  final Widget child;
  final VoidCallback? onReset;

  const GameScaffold({
    super.key,
    required this.definition,
    required this.child,
    this.onReset,
  });

  @override
  Widget build(BuildContext context) {
    return GamePage(
      title: definition.title,
      subtitle: definition.tagline,
      accent: definition.accent,
      onReset: onReset,
      child: child,
    );
  }
}
