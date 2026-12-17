import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/theme_colors.dart';

class Game2048Screen extends StatefulWidget {
  const Game2048Screen({super.key});

  @override
  State<Game2048Screen> createState() => _Game2048ScreenState();
}

class _Game2048ScreenState extends State<Game2048Screen> {
  final math.Random _random = math.Random();
  List<int> _board = List.filled(16, 0);
  List<int> _lastBoard = List.filled(16, 0); // For Undo feature
  int _score = 0;
  int _lastScore = 0;
  int _highScore = 0;
  bool _isGameOver = false;
  bool _canUndo = false;

  @override
  void initState() {
    super.initState();
    _loadHighScore();
    _resetGame();
  }

  Future<void> _loadHighScore() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _highScore = prefs.getInt('game_2048_high_score') ?? 0;
    });
  }

  Future<void> _saveHighScore() async {
    if (_score > _highScore) {
      _highScore = _score;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('game_2048_high_score', _highScore);
    }
  }

  void _resetGame() {
    setState(() {
      _board = List.filled(16, 0);
      _score = 0;
      _isGameOver = false;
      _canUndo = false;
      _spawnTile();
      _spawnTile();
      _lastBoard = List.from(_board);
      _lastScore = 0;
    });
  }

  void _undoMove() {
    if (!_canUndo) return;
    setState(() {
      _board = List.from(_lastBoard);
      _score = _lastScore;
      _isGameOver = false;
      _canUndo = false;
    });
  }

  void _spawnTile() {
    final emptyIndices = [
      for (int i = 0; i < 16; i++)
        if (_board[i] == 0) i,
    ];
    if (emptyIndices.isEmpty) return;
    final index = emptyIndices[_random.nextInt(emptyIndices.length)];
    // 90% chance of 2, 10% chance of 4
    _board[index] = _random.nextDouble() < 0.9 ? 2 : 4;
  }

  void _checkGameOver() {
    // If there are empty spots, not game over
    if (_board.contains(0)) return;

    // Check if any horizontal merges are possible
    for (int r = 0; r < 4; r++) {
      for (int c = 0; c < 3; c++) {
        if (_board[r * 4 + c] == _board[r * 4 + c + 1]) return;
      }
    }

    // Check if any vertical merges are possible
    for (int c = 0; c < 4; c++) {
      for (int r = 0; r < 3; r++) {
        if (_board[r * 4 + c] == _board[(r + 1) * 4 + c]) return;
      }
    }

    setState(() {
      _isGameOver = true;
    });
    _saveHighScore();
  }

  _SlideResult _slide(List<int> line) {
    List<int> nonZeros = line.where((val) => val != 0).toList();
    List<int> newLine = [];
    int points = 0;

    int i = 0;
    while (i < nonZeros.length) {
      if (i + 1 < nonZeros.length && nonZeros[i] == nonZeros[i + 1]) {
        int mergedVal = nonZeros[i] * 2;
        newLine.add(mergedVal);
        points += mergedVal;
        i += 2;
      } else {
        newLine.add(nonZeros[i]);
        i++;
      }
    }

    while (newLine.length < 4) {
      newLine.add(0);
    }

    return _SlideResult(newLine, points);
  }

  void _handleMoveResult(List<int> nextBoard, int points) {
    bool changed = false;
    for (int i = 0; i < 16; i++) {
      if (nextBoard[i] != _board[i]) {
        changed = true;
        break;
      }
    }
    if (changed) {
      setState(() {
        _lastBoard = List.from(_board);
        _lastScore = _score;
        _canUndo = true;

        _board = nextBoard;
        _score += points;
        _spawnTile();
        _checkGameOver();
      });
      _saveHighScore();
    }
  }

  void _slideLeft() {
    if (_isGameOver) return;
    int points = 0;
    List<int> nextBoard = List.from(_board);

    for (int r = 0; r < 4; r++) {
      final line = [
        nextBoard[r * 4],
        nextBoard[r * 4 + 1],
        nextBoard[r * 4 + 2],
        nextBoard[r * 4 + 3],
      ];
      final res = _slide(line);
      points += res.points;
      for (int c = 0; c < 4; c++) {
        nextBoard[r * 4 + c] = res.line[c];
      }
    }
    _handleMoveResult(nextBoard, points);
  }

  void _slideRight() {
    if (_isGameOver) return;
    int points = 0;
    List<int> nextBoard = List.from(_board);

    for (int r = 0; r < 4; r++) {
      final line = [
        nextBoard[r * 4 + 3],
        nextBoard[r * 4 + 2],
        nextBoard[r * 4 + 1],
        nextBoard[r * 4],
      ];
      final res = _slide(line);
      points += res.points;
      for (int c = 0; c < 4; c++) {
        nextBoard[r * 4 + (3 - c)] = res.line[c];
      }
    }
    _handleMoveResult(nextBoard, points);
  }

  void _slideUp() {
    if (_isGameOver) return;
    int points = 0;
    List<int> nextBoard = List.from(_board);

    for (int c = 0; c < 4; c++) {
      final line = [
        nextBoard[c],
        nextBoard[c + 4],
        nextBoard[c + 8],
        nextBoard[c + 12],
      ];
      final res = _slide(line);
      points += res.points;
      for (int r = 0; r < 4; r++) {
        nextBoard[c + r * 4] = res.line[r];
      }
    }
    _handleMoveResult(nextBoard, points);
  }

  void _slideDown() {
    if (_isGameOver) return;
    int points = 0;
    List<int> nextBoard = List.from(_board);

    for (int c = 0; c < 4; c++) {
      final line = [
        nextBoard[c + 12],
        nextBoard[c + 8],
        nextBoard[c + 4],
        nextBoard[c],
      ];
      final res = _slide(line);
      points += res.points;
      for (int r = 0; r < 4; r++) {
        nextBoard[c + (3 - r) * 4] = res.line[r];
      }
    }
    _handleMoveResult(nextBoard, points);
  }

  // Helper colors for tiles
  Color _getTileColor(int value) {
    switch (value) {
      case 0:
        return const Color(0xFFCDC1B4);
      case 2:
        return const Color(0xFFEEE4DA);
      case 4:
        return const Color(0xFFEDE0C8);
      case 8:
        return const Color(0xFFF2B179);
      case 16:
        return const Color(0xFFF59563);
      case 32:
        return const Color(0xFFF67C5F);
      case 64:
        return const Color(0xFFF65E3B);
      case 128:
        return const Color(0xFFEDCF72);
      case 256:
        return const Color(0xFFEDCC61);
      case 512:
        return const Color(0xFFEDC850);
      case 1024:
        return const Color(0xFFEDC53F);
      case 2048:
        return const Color(0xFFEDC22E);
      default:
        return const Color(0xFF3C3A32);
    }
  }

  int get _targetTile {
    int highest = 0;
    for (final v in _board) {
      if (v > highest) highest = v;
    }
    if (highest < 2) return 8;
    return highest * 2;
  }

  Color _getTileTextColor(int value) {
    if (value <= 4) {
      return const Color(0xFF776E65);
    }
    return Colors.white;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Scaffold(
      backgroundColor: colors.scaffold,
      appBar: AppBar(
        title: Text(
          '2048',
          style: TextStyle(
            color: colors.textPrimary,
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: IconThemeData(color: colors.textPrimary),
        actions: [
          IconButton(
            icon: Icon(
              Icons.undo,
              color: _canUndo ? colors.accent : colors.textHint,
            ),
            onPressed: _canUndo ? _undoMove : null,
          ),
          IconButton(
            icon: Icon(Icons.refresh, color: colors.textPrimary),
            onPressed: _resetGame,
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          child: Column(
            children: [
              // Scores
              Row(
                children: [
                  Expanded(
                    child: _ScoreBox(
                      label: 'SCORE',
                      score: _score,
                      colors: colors,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _ScoreBox(
                      label: 'BEST',
                      score: _highScore,
                      colors: colors,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _TargetBox(target: _targetTile, colors: colors),
                  ),
                ],
              ),
              const SizedBox(height: 24),

              // Game Grid Box
              Expanded(
                child: Center(
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: GestureDetector(
                      onHorizontalDragEnd: (details) {
                        if (details.primaryVelocity == null) return;
                        if (details.primaryVelocity! > 0) {
                          _slideRight();
                        } else {
                          _slideLeft();
                        }
                      },
                      onVerticalDragEnd: (details) {
                        if (details.primaryVelocity == null) return;
                        if (details.primaryVelocity! > 0) {
                          _slideDown();
                        } else {
                          _slideUp();
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFBBADA0),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: colors.divider, width: 1.5),
                        ),
                        child: Stack(
                          children: [
                            GridView.builder(
                              physics: const NeverScrollableScrollPhysics(),
                              gridDelegate:
                                  const SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: 4,
                                    crossAxisSpacing: 10,
                                    mainAxisSpacing: 10,
                                  ),
                              itemCount: 16,
                              itemBuilder: (context, index) {
                                final val = _board[index];
                                return AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 120),
                                  child: Container(
                                    key: ValueKey('${index}_$val'),
                                    decoration: BoxDecoration(
                                      color: _getTileColor(val),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Center(
                                      child:
                                          val == 0
                                              ? null
                                              : Text(
                                                '$val',
                                                style: TextStyle(
                                                  fontSize:
                                                      val >= 1000
                                                          ? 18
                                                          : val >= 100
                                                          ? 22
                                                          : 26,
                                                  fontWeight: FontWeight.w900,
                                                  color: _getTileTextColor(val),
                                                ),
                                              ),
                                    ),
                                  ),
                                );
                              },
                            ),

                            // Game Over Screen overlay
                            if (_isGameOver)
                              Container(
                                decoration: BoxDecoration(
                                  color: Colors.white.withAlpha(180),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Center(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.sentiment_very_dissatisfied,
                                        color: Color(0xFF776E65),
                                        size: 60,
                                      ),
                                      const SizedBox(height: 12),
                                      const Text(
                                        'Game Over!',
                                        style: TextStyle(
                                          color: Color(0xFF776E65),
                                          fontSize: 26,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        'You scored $_score points',
                                        style: const TextStyle(
                                          color: Color(0xFF776E65),
                                          fontSize: 15,
                                        ),
                                      ),
                                      const SizedBox(height: 20),
                                      ElevatedButton(
                                        onPressed: _resetGame,
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: const Color(
                                            0xFF8F7A66,
                                          ),
                                          foregroundColor: Colors.white,
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 24,
                                            vertical: 12,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                          ),
                                        ),
                                        child: const Text(
                                          'Try Again',
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 20),
              Text(
                'Swipe in any direction to slide tiles.\nWhen two tiles with the same number touch, they merge into one!',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: colors.textSecondary,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 30),
            ],
          ),
        ),
      ),
    );
  }
}

class _ScoreBox extends StatelessWidget {
  final String label;
  final int score;
  final AppSemanticColors colors;

  const _ScoreBox({
    required this.label,
    required this.score,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFBBADA0),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        children: [
          Text(
            label,
            style: const TextStyle(
              color: Color(0xFFEEE4DA),
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '$score',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.w900,
              fontFamily: 'monospace',
            ),
          ),
        ],
      ),
    );
  }
}

class _TargetBox extends StatelessWidget {
  final int target;
  final AppSemanticColors colors;

  const _TargetBox({required this.target, required this.colors});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFBBADA0),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        children: [
          const Text(
            'NEXT',
            style: TextStyle(
              color: Color(0xFFEEE4DA),
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '$target',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.w900,
              fontFamily: 'monospace',
            ),
          ),
        ],
      ),
    );
  }
}

class _SlideResult {
  final List<int> line;
  final int points;
  _SlideResult(this.line, this.points);
}
