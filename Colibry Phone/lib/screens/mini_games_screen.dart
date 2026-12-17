import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/theme_colors.dart';

// ==========================================
// 1. TIC-TAC-TOE (NOUGHTS) GAME SCREEN
// ==========================================
class TicTacToeGameScreen extends StatefulWidget {
  const TicTacToeGameScreen({super.key});

  @override
  State<TicTacToeGameScreen> createState() => _TicTacToeGameScreenState();
}

class _TicTacToeGameScreenState extends State<TicTacToeGameScreen> {
  final math.Random _random = math.Random();
  List<String> _board = List.filled(9, '');
  String _status = 'Your turn';
  int _wins = 0;
  int _losses = 0;
  int _draws = 0;
  bool _locked = false;
  bool _restarting = false;
  Timer? _restartTimer;

  // Game Settings
  bool _vsAI = true;
  String _difficulty = 'Hard';
  bool _isPlayerXTurn = true;

  List<int>? _winningLine;

  @override
  void dispose() {
    _restartTimer?.cancel();
    super.dispose();
  }

  void _reset() {
    _restartTimer?.cancel();
    setState(() {
      _board = List.filled(9, '');
      _status = _vsAI ? 'Your turn' : 'Player X turn';
      _locked = false;
      _isPlayerXTurn = true;
      _winningLine = null;
      _restarting = false;
    });
  }

  void _scheduleRestart() {
    if (_restarting) return;
    setState(() => _restarting = true);
    _restartTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) _reset();
    });
  }

  void _play(int index) {
    if (_locked || _board[index].isNotEmpty || _winningLine != null) return;
    if (_vsAI) {
      setState(() {
        _board[index] = 'X';
        _checkGameEnd();
      });
      if (_winningLine == null && !_board.every((v) => v.isNotEmpty)) {
        _locked = true;
        setState(() => _status = 'Thinking...');
        Future.delayed(const Duration(milliseconds: 400), () {
          if (!mounted) return;
          final move = _getAIMove();
          setState(() {
            if (move != null) _board[move] = 'O';
            _locked = false;
            _checkGameEnd();
          });
        });
      }
    } else {
      setState(() {
        _board[index] = _isPlayerXTurn ? 'X' : 'O';
        _isPlayerXTurn = !_isPlayerXTurn;
        _checkGameEnd();
      });
    }
  }

  int? _getAIMove() {
    if (_difficulty == 'Hard') return _bestMoveMinimax();
    final open = [
      for (int i = 0; i < 9; i++)
        if (_board[i].isEmpty) i,
    ];
    if (open.isEmpty) return null;
    for (final marker in ['O', 'X']) {
      for (final i in open) {
        final test = [..._board]..[i] = marker;
        if (_checkWinner(test) != null) return i;
      }
    }
    if (_board[4].isEmpty) return 4;
    return open[_random.nextInt(open.length)];
  }

  int _minimax(List<String> b, int depth, bool isMaxing) {
    final winner = _checkWinner(b);
    if (winner == 'O') return 10 - depth;
    if (winner == 'X') return depth - 10;
    if (winner == 'draw') return 0;
    if (isMaxing) {
      int bestScore = -1000;
      for (int i = 0; i < 9; i++) {
        if (b[i].isEmpty) {
          b[i] = 'O';
          int score = _minimax(b, depth + 1, false);
          b[i] = '';
          bestScore = math.max(bestScore, score);
        }
      }
      return bestScore;
    } else {
      int bestScore = 1000;
      for (int i = 0; i < 9; i++) {
        if (b[i].isEmpty) {
          b[i] = 'X';
          int score = _minimax(b, depth + 1, true);
          b[i] = '';
          bestScore = math.min(bestScore, score);
        }
      }
      return bestScore;
    }
  }

  int? _bestMoveMinimax() {
    int bestScore = -1000;
    int? move;
    for (int i = 0; i < 9; i++) {
      if (_board[i].isEmpty) {
        _board[i] = 'O';
        int score = _minimax(_board, 0, false);
        _board[i] = '';
        if (score > bestScore) {
          bestScore = score;
          move = i;
        }
      }
    }
    return move;
  }

  String? _checkWinner(List<String> b) {
    const wins = [
      [0, 1, 2],
      [3, 4, 5],
      [6, 7, 8],
      [0, 3, 6],
      [1, 4, 7],
      [2, 5, 8],
      [0, 4, 8],
      [2, 4, 6],
    ];
    for (final w in wins) {
      if (b[w[0]].isNotEmpty && b[w[0]] == b[w[1]] && b[w[1]] == b[w[2]])
        return b[w[0]];
    }
    if (b.every((v) => v.isNotEmpty)) return 'draw';
    return null;
  }

  void _checkGameEnd() {
    const wins = [
      [0, 1, 2],
      [3, 4, 5],
      [6, 7, 8],
      [0, 3, 6],
      [1, 4, 7],
      [2, 5, 8],
      [0, 4, 8],
      [2, 4, 6],
    ];
    for (final w in wins) {
      if (_board[w[0]].isNotEmpty &&
          _board[w[0]] == _board[w[1]] &&
          _board[w[1]] == _board[w[2]]) {
        _winningLine = w;
        final winner = _board[w[0]];
        if (_vsAI) {
          if (winner == 'X') {
            _wins++;
            _status = 'You won!';
          } else {
            _losses++;
            _status = 'AI won';
          }
        } else {
          _status = 'Player $winner won!';
        }
        _scheduleRestart();
        return;
      }
    }
    if (_board.every((v) => v.isNotEmpty)) {
      if (_vsAI) _draws++;
      _status = 'Draw game';
      _scheduleRestart();
    } else {
      _status =
          _vsAI
              ? (_locked ? 'Thinking...' : 'Your turn')
              : (_isPlayerXTurn ? 'Player X turn' : 'Player O turn');
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return _MiniGameShell(
      title: 'Noughts',
      score: _wins,
      subtitle: _vsAI ? 'W:$_wins L:$_losses D:$_draws' : '2-Player',
      actions: [IconButton(onPressed: _reset, icon: const Icon(Icons.refresh))],
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ChoiceChip(
                label: const Text('VS AI'),
                selected: _vsAI,
                onSelected: (val) {
                  setState(() {
                    _vsAI = val;
                    _reset();
                  });
                },
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                label: const Text('Pass & Play'),
                selected: !_vsAI,
                onSelected: (val) {
                  setState(() {
                    _vsAI = !val;
                    _reset();
                  });
                },
              ),
            ],
          ),
          if (_vsAI) ...[
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ChoiceChip(
                  label: const Text('Easy'),
                  selected: _difficulty == 'Easy',
                  onSelected: (val) {
                    if (val) {
                      _difficulty = 'Easy';
                      _reset();
                    }
                  },
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('Hard'),
                  selected: _difficulty == 'Hard',
                  onSelected: (val) {
                    if (val) {
                      _difficulty = 'Hard';
                      _reset();
                    }
                  },
                ),
              ],
            ),
          ],
          const SizedBox(height: 16),
          _StatusText(
            _restarting ? 'Restarting...' : _status,
            color: colors.textSecondary,
          ),
          const SizedBox(height: 18),
          AspectRatio(
            aspectRatio: 1,
            child: Stack(
              children: [
                GridView.builder(
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                  ),
                  itemCount: 9,
                  itemBuilder: (_, i) {
                    final value = _board[i];
                    return InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () => _play(i),
                      child: Container(
                        decoration: BoxDecoration(
                          color: colors.surface,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color:
                                _winningLine != null &&
                                        _winningLine!.contains(i)
                                    ? colors.success
                                    : colors.divider,
                            width: 1.5,
                          ),
                        ),
                        child: Center(
                          child: AnimatedScale(
                            scale: value.isNotEmpty ? 1.0 : 0.0,
                            duration: const Duration(milliseconds: 250),
                            curve: Curves.elasticOut,
                            child: Text(
                              value,
                              style: TextStyle(
                                fontSize: 44,
                                fontWeight: FontWeight.w900,
                                color:
                                    value == 'X'
                                        ? colors.accent
                                        : colors.success,
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
                if (_winningLine != null)
                  IgnorePointer(
                    child: CustomPaint(
                      size: Size.infinite,
                      painter: _TicTacToePainter(
                        winningLine: _winningLine,
                        color: colors.destructive,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TicTacToePainter extends CustomPainter {
  final List<int>? winningLine;
  final Color color;
  _TicTacToePainter({required this.winningLine, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    if (winningLine == null) return;
    final cellWidth = size.width / 3;
    final cellHeight = size.height / 3;
    final startOffset = Offset(
      (winningLine![0] % 3 + 0.5) * cellWidth,
      (winningLine![0] ~/ 3 + 0.5) * cellHeight,
    );
    final endOffset = Offset(
      (winningLine![2] % 3 + 0.5) * cellWidth,
      (winningLine![2] ~/ 3 + 0.5) * cellHeight,
    );
    canvas.drawLine(
      startOffset,
      endOffset,
      Paint()
        ..color = color
        ..strokeWidth = 6.5
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _TicTacToePainter old) => true;
}

// ==========================================
// 2. MEMORY MATCH GAME SCREEN
// ==========================================
class MemoryMatchGameScreen extends StatefulWidget {
  const MemoryMatchGameScreen({super.key});

  @override
  State<MemoryMatchGameScreen> createState() => _MemoryMatchGameScreenState();
}

class _MemoryMatchGameScreenState extends State<MemoryMatchGameScreen> {
  final math.Random _random = math.Random();
  final List<IconData> _iconPool = const [
    Icons.favorite_rounded,
    Icons.star_rounded,
    Icons.pets_rounded,
    Icons.celebration_rounded,
    Icons.palette_rounded,
    Icons.music_note_rounded,
    Icons.directions_car_rounded,
    Icons.wb_sunny_rounded,
    Icons.flight_rounded,
    Icons.diamond_rounded,
    Icons.rocket_launch_rounded,
    Icons.anchor_rounded,
  ];

  late List<IconData> _cards;
  final Set<int> _matched = {};
  final List<int> _open = [];
  int _moves = 0;
  int _highScore = 999;
  bool _locked = false;
  int _pairCount = 12;

  @override
  void initState() {
    super.initState();
    _loadHighScore();
    _reset();
  }

  void _reset() {
    _cards = [..._iconPool.take(_pairCount), ..._iconPool.take(_pairCount)]
      ..shuffle(_random);
    _matched.clear();
    _open.clear();
    _moves = 0;
    _locked = false;
    setState(() {});
  }

  Future<void> _loadHighScore() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() => _highScore = prefs.getInt('memory_high_score') ?? 999);
  }

  Future<void> _saveHighScore() async {
    if (_moves < _highScore) {
      _highScore = _moves;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('memory_high_score', _highScore);
    }
  }

  void _flip(int index) {
    if (_locked || _matched.contains(index) || _open.contains(index)) return;
    setState(() => _open.add(index));
    if (_open.length == 2) {
      _moves++;
      final a = _open[0];
      final b = _open[1];
      if (_cards[a] == _cards[b]) {
        setState(() {
          _matched.addAll([a, b]);
          _open.clear();
        });
        if (_matched.length == _cards.length) _saveHighScore();
      } else {
        _locked = true;
        Future.delayed(const Duration(milliseconds: 550), () {
          if (!mounted) return;
          setState(() {
            _open.clear();
            _locked = false;
          });
        });
      }
    }
  }

  int _getStarRating() {
    if (_moves <= _pairCount + 2) return 3;
    if (_moves <= (_pairCount * 1.8).round()) return 2;
    return 1;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final bestScoreStr = _highScore == 999 ? '-' : '$_highScore';
    final gridColumns = 4;
    final gridRows = (_cards.length / gridColumns).ceil();
    return _MiniGameShell(
      title: 'Memory',
      score: _matched.length ~/ 2,
      subtitle: 'Moves $_moves (Best: $bestScoreStr)',
      actions: [IconButton(onPressed: _reset, icon: const Icon(Icons.refresh))],
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _diffChip(6, '6 Pairs'),
              const SizedBox(width: 6),
              _diffChip(8, '8 Pairs'),
              const SizedBox(width: 6),
              _diffChip(12, '12 Pairs'),
            ],
          ),
          const SizedBox(height: 8),
          if (_matched.length == _cards.length) ...[
            _StatusText('Board Cleared!', color: colors.success),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(
                3,
                (i) => Icon(
                  Icons.star_rounded,
                  color: i < _getStarRating() ? Colors.amber : colors.divider,
                  size: 32,
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final boardWidth = math.min(
                  constraints.maxWidth,
                  constraints.maxHeight * gridColumns / gridRows,
                );
                return Center(
                  child: SizedBox(
                    width: boardWidth,
                    height: boardWidth * gridRows / gridColumns,
                    child: GridView.builder(
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: gridColumns,
                        mainAxisSpacing: 6,
                        crossAxisSpacing: 6,
                      ),
                      itemCount: _cards.length,
                      itemBuilder: (_, i) {
                        final visible =
                            _matched.contains(i) || _open.contains(i);
                        return _MemoryCard(
                          visible: visible,
                          icon: _cards[i],
                          colors: colors,
                          onTap: () => _flip(i),
                        );
                      },
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _diffChip(int pairs, String label) {
    return GestureDetector(
      onTap: () {
        _pairCount = pairs;
        _reset();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color:
              _pairCount == pairs
                  ? context.colors.accent.withAlpha(30)
                  : context.colors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color:
                _pairCount == pairs
                    ? context.colors.accent
                    : context.colors.divider,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            color:
                _pairCount == pairs
                    ? context.colors.accent
                    : context.colors.textSecondary,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class _MemoryCard extends StatelessWidget {
  final bool visible;
  final IconData icon;
  final AppSemanticColors colors;
  final VoidCallback onTap;
  const _MemoryCard({
    required this.visible,
    required this.icon,
    required this.colors,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 300),
        transitionBuilder: (child, animation) {
          final rotate = Tween<double>(
            begin: math.pi,
            end: 0.0,
          ).animate(animation);
          return AnimatedBuilder(
            animation: rotate,
            child: child,
            builder: (context, child) {
              final isFront = (child!.key == const ValueKey(true));
              var tilt = ((animation.value - 0.5).abs() - 0.5) * 0.003;
              tilt = isFront ? -tilt : tilt;
              final value =
                  isFront ? math.min(rotate.value, math.pi / 2) : rotate.value;
              return Transform(
                transform: Matrix4.rotationY(value)..setEntry(3, 0, tilt),
                alignment: Alignment.center,
                child: child,
              );
            },
          );
        },
        child:
            visible
                ? Container(
                  key: const ValueKey(true),
                  decoration: BoxDecoration(
                    color: colors.accentDim,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: colors.accent, width: 2),
                  ),
                  child: Center(
                    child: Icon(icon, size: 30, color: colors.textPrimary),
                  ),
                )
                : Container(
                  key: const ValueKey(false),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [colors.surface, colors.surfaceAlt],
                    ),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: colors.divider, width: 1.5),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withAlpha(20),
                        blurRadius: 4,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Center(
                    child: Icon(
                      Icons.help_outline_rounded,
                      size: 28,
                      color: colors.textHint,
                    ),
                  ),
                ),
      ),
    );
  }
}

// ==========================================
// 3. REFLEX GAME SCREEN
// ==========================================
class ReflexGameScreen extends StatefulWidget {
  const ReflexGameScreen({super.key});

  @override
  State<ReflexGameScreen> createState() => _ReflexGameScreenState();
}

class _ReflexGameScreenState extends State<ReflexGameScreen> {
  final math.Random _random = math.Random();
  Timer? _countdownTimer;
  Timer? _decayTimer;
  int _active = 4;
  int _bombActive = -1;
  bool _isGolden = false;
  int _score = 0;
  int _highScore = 0;
  int _seconds = 30;
  bool _running = true;
  int _combo = 0;
  int _bestCombo = 0;
  int _multiplier = 1;
  double _ringProgress = 1.0;
  int _difficulty = 0;
  static const _difficulties = ['Easy', 'Normal', 'Hard'];

  @override
  void initState() {
    super.initState();
    _loadHighScore();
    _reset();
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _decayTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadHighScore() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() => _highScore = prefs.getInt('reflex_high_score') ?? 0);
  }

  Future<void> _saveHighScore() async {
    if (_score > _highScore) {
      _highScore = _score;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('reflex_high_score', _highScore);
    }
  }

  void _reset() {
    _countdownTimer?.cancel();
    _decayTimer?.cancel();
    _score = 0;
    _seconds = 30;
    _combo = 0;
    _bestCombo = 0;
    _multiplier = 1;
    _running = true;
    _setupTargets();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {
        _seconds--;
        if (_seconds <= 0) {
          _running = false;
          _countdownTimer?.cancel();
          _decayTimer?.cancel();
          _saveHighScore();
        }
      });
    });
    setState(() {});
  }

  void _startDecayTimer() {
    _decayTimer?.cancel();
    _ringProgress = 1.0;
    final baseStep = [0.018, 0.025, 0.035][_difficulty];
    final double step = _isGolden ? baseStep * 1.6 : baseStep;
    _decayTimer = Timer.periodic(const Duration(milliseconds: 30), (t) {
      if (!mounted || !_running) {
        t.cancel();
        return;
      }
      setState(() {
        _ringProgress -= step;
        if (_ringProgress <= 0) {
          _combo = 0;
          _multiplier = 1;
          _setupTargets();
        }
      });
    });
  }

  void _setupTargets() {
    _active = _random.nextInt(9);
    _isGolden = _random.nextDouble() < 0.15;
    if (_random.nextDouble() < 0.20) {
      int b;
      do {
        b = _random.nextInt(9);
      } while (b == _active);
      _bombActive = b;
    } else {
      _bombActive = -1;
    }
    _startDecayTimer();
  }

  void _tap(int index) {
    if (!_running) return;
    setState(() {
      if (index == _active) {
        _combo++;
        if (_combo > _bestCombo) _bestCombo = _combo;
        _multiplier = math.min(5, 1 + _combo ~/ 4);
        _score += (_isGolden ? 3 : 1) * _multiplier;
        _setupTargets();
      } else if (index == _bombActive) {
        _score = math.max(0, _score - (_difficulty + 1) * 2);
        _combo = 0;
        _multiplier = 1;
        _setupTargets();
      } else {
        _score = math.max(0, _score - 1);
        _combo = 0;
        _multiplier = 1;
        _setupTargets();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return _MiniGameShell(
      title: 'Reflex',
      score: _score,
      subtitle:
          '${_seconds}s ${_difficulties[_difficulty]} (Best: $_highScore)',
      actions: [IconButton(onPressed: _reset, icon: const Icon(Icons.refresh))],
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(
              3,
              (i) => Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: ChoiceChip(
                  label: Text(
                    _difficulties[i],
                    style: const TextStyle(fontSize: 11),
                  ),
                  selected: _difficulty == i,
                  onSelected: (_) {
                    _difficulty = i;
                    _reset();
                  },
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _ScorePill(label: 'Combo', value: 'x$_combo'),
              const SizedBox(width: 8),
              _ScorePill(label: 'Mult', value: '${_multiplier}x'),
              const SizedBox(width: 8),
              _ScorePill(label: 'Best', value: 'x$_bestCombo'),
            ],
          ),
          const SizedBox(height: 12),
          if (!_running) _StatusText('Time\'s up!', color: colors.destructive),
          const SizedBox(height: 12),
          AspectRatio(
            aspectRatio: 1,
            child: GridView.builder(
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
              ),
              itemCount: 9,
              itemBuilder: (_, i) {
                final isActive = (i == _active);
                final isBomb = (i == _bombActive);
                Color cardColor = colors.surface;
                if (isActive) {
                  cardColor = _isGolden ? Colors.amberAccent : colors.success;
                } else if (isBomb) {
                  cardColor = colors.destructive.withAlpha(200);
                }
                return InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => _tap(i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    decoration: BoxDecoration(
                      color: cardColor,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color:
                            isActive
                                ? (_isGolden ? Colors.amber : colors.success)
                                : (isBomb ? Colors.red : colors.divider),
                        width: isActive ? 2.5 : 1.5,
                      ),
                      boxShadow:
                          isActive
                              ? [
                                BoxShadow(
                                  color: (_isGolden
                                          ? Colors.amber
                                          : colors.success)
                                      .withAlpha(60),
                                  blurRadius: 12,
                                  spreadRadius: 2,
                                ),
                              ]
                              : null,
                    ),
                    child: Center(
                      child:
                          isActive
                              ? CustomPaint(
                                size: Size.infinite,
                                painter: _ReflexTargetPainter(
                                  progress: _ringProgress,
                                  color:
                                      _isGolden ? Colors.amber : Colors.white,
                                ),
                              )
                              : (isBomb
                                  ? const Icon(
                                    Icons.dangerous,
                                    color: Colors.white,
                                    size: 36,
                                  )
                                  : Icon(
                                    Icons.touch_app,
                                    color: colors.textHint.withAlpha(80),
                                    size: 24,
                                  )),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _ReflexTargetPainter extends CustomPainter {
  final double progress;
  final Color color;
  _ReflexTargetPainter({required this.progress, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final maxRadius = math.min(size.width, size.height) / 2;
    canvas.drawCircle(
      center,
      maxRadius * 0.4,
      Paint()
        ..color = color
        ..style = PaintingStyle.fill,
    );
    canvas.drawCircle(
      center,
      maxRadius * 0.85 * progress,
      Paint()
        ..color = color.withAlpha((progress * 255).round().clamp(100, 255))
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5,
    );
  }

  @override
  bool shouldRepaint(covariant _ReflexTargetPainter old) => true;
}

// ==========================================
// COMMON SHARED GAME WIDGETS
// ==========================================
class _MiniGameShell extends StatelessWidget {
  final String title;
  final int score;
  final String? subtitle;
  final List<Widget> actions;
  final Widget child;
  const _MiniGameShell({
    required this.title,
    required this.score,
    required this.child,
    this.subtitle,
    this.actions = const [],
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Scaffold(
      backgroundColor: colors.scaffold,
      appBar: AppBar(
        title: Text(
          title,
          style: TextStyle(
            color: colors.textPrimary,
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: IconThemeData(color: colors.textPrimary),
        actions: actions,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 18),
          child: Column(
            children: [
              Row(
                children: [
                  _ScorePill(label: 'Score', value: '$score'),
                  const SizedBox(width: 8),
                  if (subtitle != null)
                    _ScorePill(label: 'Info', value: subtitle!),
                ],
              ),
              const SizedBox(height: 18),
              Expanded(child: child),
            ],
          ),
        ),
      ),
    );
  }
}

class _ScorePill extends StatelessWidget {
  final String label;
  final String value;
  const _ScorePill({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colors.divider),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(
              color: colors.textHint,
              fontSize: 11,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            value,
            style: TextStyle(
              color: colors.textPrimary,
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusText extends StatelessWidget {
  final String text;
  final Color color;
  const _StatusText(this.text, {required this.color});

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(color: color, fontSize: 18, fontWeight: FontWeight.w800),
    );
  }
}
