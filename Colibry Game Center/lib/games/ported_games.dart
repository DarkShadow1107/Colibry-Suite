import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:zenith_ui/zenith_ui.dart';

import '../models/game_definition.dart';
import '../services/game_stats_service.dart';
import '../screens/game_screen.dart';
import '../ui/game_widgets.dart';

// -----------------------------------------------------------------------------
// TETRIS
// -----------------------------------------------------------------------------

class TetrisGame extends StatefulWidget {
  final GameDefinition definition;

  const TetrisGame({super.key, required this.definition});

  @override
  State<TetrisGame> createState() => _TetrisGameState();
}

class _TetrisGameState extends State<TetrisGame>
    with GameLifecycleState<TetrisGame> {
  static const _width = 10;
  static const _height = 20;
  static const _colors = [
    Color(0xFF00E5FF),
    Color(0xFF3366FF),
    Color(0xFFFFA500),
    Color(0xFFFFFF00),
    Color(0xFF00FF88),
    Color(0xFF8A2BE2),
    Color(0xFFFF2E93),
  ];
  static const _templates = <List<List<int>>>[
    [
      [1, 1, 1, 1],
    ],
    [
      [1, 0, 0],
      [1, 1, 1],
    ],
    [
      [0, 0, 1],
      [1, 1, 1],
    ],
    [
      [1, 1],
      [1, 1],
    ],
    [
      [0, 1, 1],
      [1, 1, 0],
    ],
    [
      [0, 1, 0],
      [1, 1, 1],
    ],
    [
      [1, 1, 0],
      [0, 1, 1],
    ],
  ];

  final _random = math.Random();
  late List<List<Color?>> _board;
  late int _nextType;
  _TetrisPiece? _piece;
  Timer? _timer;
  int _score = 0;
  int _lines = 0;
  int _level = 1;
  bool _gameOver = false;
  bool _recorded = false;

  @override
  void initState() {
    super.initState();
    _reset();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  void onGamePaused() {
    _timer?.cancel();
    _timer = null;
  }

  @override
  void onGameResumed() {
    if (!_gameOver && _piece != null && _timer == null) _startTimer();
  }

  void _reset() {
    _timer?.cancel();
    _board = List.generate(_height, (_) => List<Color?>.filled(_width, null));
    _score = 0;
    _lines = 0;
    _level = 1;
    _gameOver = false;
    _recorded = false;
    _nextType = _random.nextInt(_templates.length);
    _spawn();
    _startTimer();
    if (mounted) setState(() {});
  }

  void _startTimer() {
    _timer = Timer.periodic(
      Duration(milliseconds: math.max(100, 700 - (_level - 1) * 55)),
      (_) => _tick(),
    );
  }

  void _restartTimerForLevel() {
    _timer?.cancel();
    _startTimer();
  }

  void _spawn() {
    final type = _nextType;
    _nextType = _random.nextInt(_templates.length);
    final cells = _copyMatrix(_templates[type]);
    final piece = _TetrisPiece(
      type: type,
      cells: cells,
      x: (_width - cells.first.length) ~/ 2,
      y: 0,
      color: _colors[type],
    );
    if (!_valid(piece.cells, piece.x, piece.y)) {
      _piece = null;
      _gameOver = true;
      _timer?.cancel();
      unawaited(_finishRun());
      return;
    }
    _piece = piece;
  }

  void _tick() {
    if (!mounted || _gameOver || _piece == null) return;
    if (_valid(_piece!.cells, _piece!.x, _piece!.y + 1)) {
      setState(() => _piece!.y++);
    } else {
      _lockPiece();
    }
  }

  bool _valid(List<List<int>> cells, int x, int y) {
    for (var row = 0; row < cells.length; row++) {
      for (var col = 0; col < cells[row].length; col++) {
        if (cells[row][col] == 0) continue;
        final boardX = x + col;
        final boardY = y + row;
        if (boardX < 0 || boardX >= _width || boardY >= _height) return false;
        if (boardY >= 0 && _board[boardY][boardX] != null) return false;
      }
    }
    return true;
  }

  void _move(int dx) {
    final piece = _piece;
    if (_gameOver ||
        piece == null ||
        !_valid(piece.cells, piece.x + dx, piece.y)) {
      return;
    }
    setState(() => piece.x += dx);
  }

  void _rotate() {
    final piece = _piece;
    if (_gameOver || piece == null) return;
    final rotated = _rotateMatrix(piece.cells);
    for (final offset in [0, -1, 1, -2, 2]) {
      if (_valid(rotated, piece.x + offset, piece.y)) {
        setState(() {
          piece.cells = rotated;
          piece.x += offset;
        });
        return;
      }
    }
  }

  void _hardDrop() {
    final piece = _piece;
    if (_gameOver || piece == null) return;
    var distance = 0;
    while (_valid(piece.cells, piece.x, piece.y + 1)) {
      piece.y++;
      distance++;
    }
    _score += distance * 2;
    _lockPiece();
  }

  void _lockPiece() {
    final piece = _piece;
    if (piece == null) return;
    for (var row = 0; row < piece.cells.length; row++) {
      for (var col = 0; col < piece.cells[row].length; col++) {
        if (piece.cells[row][col] == 0) continue;
        final y = piece.y + row;
        final x = piece.x + col;
        if (y >= 0 && y < _height && x >= 0 && x < _width) {
          _board[y][x] = piece.color;
        }
      }
    }
    final cleared = _clearRows();
    if (!mounted) return;
    setState(() {
      _lines += cleared;
      if (cleared > 0) _score += [0, 100, 300, 500, 800][cleared] * _level;
      final nextLevel = (_lines ~/ 10) + 1;
      if (nextLevel != _level) {
        _level = nextLevel;
        _restartTimerForLevel();
      }
      _spawn();
    });
  }

  int _clearRows() {
    final kept =
        _board.where((row) => row.any((cell) => cell == null)).toList();
    final cleared = _height - kept.length;
    while (kept.length < _height) {
      kept.insert(0, List<Color?>.filled(_width, null));
    }
    _board = kept;
    return cleared;
  }

  Future<void> _finishRun() async {
    if (_recorded) return;
    _recorded = true;
    await gameStats.recordPlay(widget.definition.storageKey);
    await gameStats.saveBest(widget.definition.storageKey, _score);
  }

  List<List<int>> _rotateMatrix(List<List<int>> matrix) {
    final rows = matrix.length;
    final cols = matrix.first.length;
    return List.generate(
      cols,
      (col) => List.generate(rows, (row) => matrix[rows - 1 - row][col]),
    );
  }

  List<List<int>> _copyMatrix(List<List<int>> matrix) =>
      matrix.map((row) => [...row]).toList();

  int get _ghostY {
    final piece = _piece;
    if (piece == null) return 0;
    var y = piece.y;
    while (_valid(piece.cells, piece.x, y + 1)) {
      y++;
    }
    return y;
  }

  Color? _cellAt(int row, int col) {
    final base = _board[row][col];
    if (base != null) return base;
    final piece = _piece;
    if (piece == null) return null;
    final localRow = row - piece.y;
    final localCol = col - piece.x;
    if (localRow >= 0 &&
        localRow < piece.cells.length &&
        localCol >= 0 &&
        localCol < piece.cells[localRow].length &&
        piece.cells[localRow][localCol] == 1) {
      return piece.color;
    }
    if (_ghostY != piece.y) {
      final ghostRow = row - _ghostY;
      if (ghostRow >= 0 &&
          ghostRow < piece.cells.length &&
          localCol >= 0 &&
          localCol < piece.cells[ghostRow].length &&
          piece.cells[ghostRow][localCol] == 1) {
        return piece.color.withValues(alpha: 0.18);
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final accent = widget.definition.accent;
    return GameScaffold(
      definition: widget.definition,
      onReset: _reset,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 18),
        child: Column(
          children: [
            GameStatRow(
              children: [
                GameStat(label: 'Score', value: '$_score', accent: accent),
                GameStat(
                  label: 'Lines',
                  value: '$_lines',
                  accent: const Color(0xFFFFCC00),
                ),
                GameStat(
                  label: 'Level',
                  value: '$_level',
                  accent: const Color(0xFF00FF88),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Expanded(
              child: Row(
                children: [
                  Expanded(
                    child: Center(
                      child: AspectRatio(
                        aspectRatio: _width / _height,
                        child: GamePanel(
                          padding: const EdgeInsets.all(6),
                          radius: 16,
                          child: GridView.builder(
                            physics: const NeverScrollableScrollPhysics(),
                            gridDelegate:
                                const SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: _width,
                                ),
                            itemCount: _width * _height,
                            itemBuilder:
                                (context, index) => _TetrisCell(
                                  color: _cellAt(
                                    index ~/ _width,
                                    index % _width,
                                  ),
                                ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  SizedBox(
                    width: 74,
                    child: Column(
                      children: [
                        Text(
                          'NEXT',
                          style: GlassTextStyles.labelSmall.copyWith(
                            color: accent,
                          ),
                        ),
                        const SizedBox(height: 8),
                        GamePanel(
                          padding: const EdgeInsets.all(8),
                          radius: 14,
                          child: AspectRatio(
                            aspectRatio: 1,
                            child: GridView.builder(
                              physics: const NeverScrollableScrollPhysics(),
                              gridDelegate:
                                  const SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: 4,
                                  ),
                              itemCount: 16,
                              itemBuilder: (context, index) {
                                final cells = _templates[_nextType];
                                final row = index ~/ 4;
                                final col = index % 4;
                                final active =
                                    row < cells.length &&
                                    col < cells[row].length &&
                                    cells[row][col] == 1;
                                return _TetrisCell(
                                  color: active ? _colors[_nextType] : null,
                                  tiny: true,
                                );
                              },
                            ),
                          ),
                        ),
                        const Spacer(),
                        if (_gameOver)
                          Text(
                            'GAME\nOVER',
                            textAlign: TextAlign.center,
                            style: GlassTextStyles.labelSmall.copyWith(
                              color: Colors.redAccent,
                              height: 1.4,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: GameAction(
                    label: 'Left',
                    icon: Icons.arrow_back_rounded,
                    onPressed: _gameOver ? null : () => _move(-1),
                    accent: accent,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: GameAction(
                    label: 'Drop',
                    icon: Icons.keyboard_double_arrow_down_rounded,
                    onPressed: _gameOver ? null : _hardDrop,
                    accent: accent,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: GameAction(
                    label: 'Right',
                    icon: Icons.arrow_forward_rounded,
                    onPressed: _gameOver ? null : () => _move(1),
                    accent: accent,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: GameAction(
                label: 'Rotate',
                icon: Icons.rotate_right_rounded,
                onPressed: _gameOver ? null : _rotate,
                accent: accent,
                filled: false,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TetrisPiece {
  final int type;
  List<List<int>> cells;
  int x;
  int y;
  final Color color;

  _TetrisPiece({
    required this.type,
    required this.cells,
    required this.x,
    required this.y,
    required this.color,
  });
}

class _TetrisCell extends StatelessWidget {
  final Color? color;
  final bool tiny;

  const _TetrisCell({required this.color, this.tiny = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: EdgeInsets.all(tiny ? 0.5 : 1.2),
      decoration: BoxDecoration(
        color: color ?? Colors.white.withValues(alpha: 0.035),
        borderRadius: BorderRadius.circular(tiny ? 2 : 3),
        border:
            color == null
                ? null
                : Border.all(
                  color: color!.withValues(alpha: 0.8),
                  width: tiny ? 0.5 : 1,
                ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// NOUGHTS
// -----------------------------------------------------------------------------

class NoughtsGame extends StatefulWidget {
  final GameDefinition definition;

  const NoughtsGame({super.key, required this.definition});

  @override
  State<NoughtsGame> createState() => _NoughtsGameState();
}

class _NoughtsGameState extends State<NoughtsGame> {
  final _random = math.Random();
  List<String> _board = List.filled(9, '');
  bool _vsCpu = true;
  bool _smartCpu = true;
  bool _locked = false;
  String _status = 'Your turn';
  int _wins = 0;
  int _losses = 0;
  int _draws = 0;
  List<int>? _winningLine;
  Timer? _cpuTimer;
  bool _recorded = false;

  @override
  void dispose() {
    _cpuTimer?.cancel();
    super.dispose();
  }

  void _reset() {
    _cpuTimer?.cancel();
    setState(() {
      _board = List.filled(9, '');
      _locked = false;
      _status = _vsCpu ? 'Your turn' : 'Player X turn';
      _winningLine = null;
      _recorded = false;
    });
  }

  void _play(int index) {
    if (_locked || _winningLine != null || _board[index].isNotEmpty) return;
    if (!_vsCpu) {
      setState(() {
        _board[index] =
            _board.contains('X') && !_board.contains('O')
                ? 'O'
                : _nextHumanMarker;
        _checkEnd();
      });
      return;
    }
    setState(() => _board[index] = 'X');
    if (_checkEnd()) return;
    setState(() {
      _locked = true;
      _status = 'CPU is thinking…';
    });
    _cpuTimer = Timer(const Duration(milliseconds: 280), () {
      if (!mounted) return;
      final move = _cpuMove();
      setState(() {
        if (move != null) _board[move] = 'O';
        _locked = false;
        _checkEnd();
      });
    });
  }

  String get _nextHumanMarker =>
      _board.where((cell) => cell == 'X').length <=
              _board.where((cell) => cell == 'O').length
          ? 'X'
          : 'O';

  int? _cpuMove() {
    final open = [
      for (var index = 0; index < 9; index++)
        if (_board[index].isEmpty) index,
    ];
    if (open.isEmpty) return null;
    if (_smartCpu) return _bestMove();
    for (final marker in ['O', 'X']) {
      for (final move in open) {
        final test = [..._board]..[move] = marker;
        if (_winner(test) != null) return move;
      }
    }
    if (_board[4].isEmpty) return 4;
    return open[_random.nextInt(open.length)];
  }

  int _bestMove() {
    var score = -1000;
    var move = 0;
    for (var index = 0; index < 9; index++) {
      if (_board[index].isNotEmpty) continue;
      _board[index] = 'O';
      final current = _minimax(_board, false, 0);
      _board[index] = '';
      if (current > score) {
        score = current;
        move = index;
      }
    }
    return move;
  }

  int _minimax(List<String> board, bool maximizing, int depth) {
    final result = _winner(board);
    if (result == 'O') return 10 - depth;
    if (result == 'X') return depth - 10;
    if (result == 'draw') return 0;
    var best = maximizing ? -1000 : 1000;
    for (var index = 0; index < 9; index++) {
      if (board[index].isNotEmpty) continue;
      board[index] = maximizing ? 'O' : 'X';
      final score = _minimax(board, !maximizing, depth + 1);
      board[index] = '';
      best = maximizing ? math.max(best, score) : math.min(best, score);
    }
    return best;
  }

  String? _winner(List<String> board) {
    const lines = [
      [0, 1, 2],
      [3, 4, 5],
      [6, 7, 8],
      [0, 3, 6],
      [1, 4, 7],
      [2, 5, 8],
      [0, 4, 8],
      [2, 4, 6],
    ];
    for (final line in lines) {
      if (board[line[0]].isNotEmpty &&
          board[line[0]] == board[line[1]] &&
          board[line[1]] == board[line[2]]) {
        return board[line[0]];
      }
    }
    if (board.every((cell) => cell.isNotEmpty)) return 'draw';
    return null;
  }

  bool _checkEnd() {
    const lines = [
      [0, 1, 2],
      [3, 4, 5],
      [6, 7, 8],
      [0, 3, 6],
      [1, 4, 7],
      [2, 5, 8],
      [0, 4, 8],
      [2, 4, 6],
    ];
    for (final line in lines) {
      if (_board[line[0]].isNotEmpty &&
          _board[line[0]] == _board[line[1]] &&
          _board[line[1]] == _board[line[2]]) {
        _winningLine = line;
        final winner = _board[line[0]];
        if (_vsCpu) {
          if (winner == 'X') {
            _wins++;
            _status = 'You won!';
          } else {
            _losses++;
            _status = 'CPU won';
          }
          unawaited(_recordRun(_wins));
        } else {
          _status = 'Player $winner won!';
        }
        return true;
      }
    }
    if (_board.every((cell) => cell.isNotEmpty)) {
      _draws++;
      _status = 'Draw game';
      if (_vsCpu) unawaited(_recordRun(_wins));
      return true;
    }
    _status =
        _vsCpu
            ? (_locked ? 'CPU is thinking…' : 'Your turn')
            : '${_nextHumanMarker == 'X' ? 'Player X' : 'Player O'} turn';
    return false;
  }

  Future<void> _recordRun(int score) async {
    if (_recorded) return;
    _recorded = true;
    await gameStats.recordPlay(widget.definition.storageKey);
    await gameStats.saveBest(widget.definition.storageKey, score);
  }

  @override
  Widget build(BuildContext context) {
    final accent = widget.definition.accent;
    return GameScaffold(
      definition: widget.definition,
      onReset: _reset,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            GameStatRow(
              children: [
                GameStat(label: 'Wins', value: '$_wins', accent: accent),
                GameStat(
                  label: 'Losses',
                  value: '$_losses',
                  accent: Colors.redAccent,
                ),
                GameStat(
                  label: 'Draws',
                  value: '$_draws',
                  accent: const Color(0xFFFFCC00),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                GameChip(
                  label: 'VS CPU',
                  selected: _vsCpu,
                  accent: accent,
                  onTap: () {
                    setState(() => _vsCpu = true);
                    _reset();
                  },
                ),
                const SizedBox(width: 8),
                GameChip(
                  label: 'PASS & PLAY',
                  selected: !_vsCpu,
                  accent: accent,
                  onTap: () {
                    setState(() => _vsCpu = false);
                    _reset();
                  },
                ),
                if (_vsCpu) ...[
                  const SizedBox(width: 8),
                  GameChip(
                    label: _smartCpu ? 'SMART' : 'CASUAL',
                    selected: true,
                    accent: const Color(0xFF00FF88),
                    onTap: () {
                      setState(() => _smartCpu = !_smartCpu);
                      _reset();
                    },
                  ),
                ],
              ],
            ),
            const SizedBox(height: 14),
            Text(
              _status,
              style: GlassTextStyles.bodyLarge.copyWith(
                color: _winningLine == null ? Colors.white70 : accent,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: Center(
                child: AspectRatio(
                  aspectRatio: 1,
                  child: GridView.builder(
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 3,
                          mainAxisSpacing: 10,
                          crossAxisSpacing: 10,
                        ),
                    itemCount: 9,
                    itemBuilder: (context, index) {
                      final value = _board[index];
                      final selected = _winningLine?.contains(index) ?? false;
                      return Semantics(
                        button: true,
                        label: value.isEmpty ? 'Empty cell' : 'Cell $value',
                        onTap: () => _play(index),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(18),
                          onTap: () => _play(index),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            decoration: BoxDecoration(
                              color:
                                  selected
                                      ? accent.withValues(alpha: 0.22)
                                      : Colors.white.withValues(alpha: 0.06),
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color:
                                    selected
                                        ? accent
                                        : Colors.white.withValues(alpha: 0.12),
                                width: selected ? 2 : 1,
                              ),
                            ),
                            child: Center(
                              child: Text(
                                value,
                                style: TextStyle(
                                  color:
                                      value == 'X'
                                          ? accent
                                          : const Color(0xFF00FF88),
                                  fontSize: 48,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'X goes first  ·  Smart CPU never gives away a free line',
              textAlign: TextAlign.center,
              style: GlassTextStyles.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// MEMORY MATCH
// -----------------------------------------------------------------------------

class MemoryMatchGame extends StatefulWidget {
  final GameDefinition definition;

  const MemoryMatchGame({super.key, required this.definition});

  @override
  State<MemoryMatchGame> createState() => _MemoryMatchGameState();
}

class _MemoryMatchGameState extends State<MemoryMatchGame> {
  static const _symbols = [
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
  final _random = math.Random();
  late List<int> _cards;
  final _open = <int>[];
  final _matched = <int>{};
  int _pairs = 8;
  int _moves = 0;
  int _best = 0;
  bool _locked = false;
  bool _recorded = false;
  int _roundToken = 0;

  @override
  void initState() {
    super.initState();
    _best = gameStats.best(widget.definition.storageKey);
    _newBoard();
  }

  void _newBoard() {
    _roundToken++;
    _cards = [
      ...List.generate(_pairs, (index) => index),
      ...List.generate(_pairs, (index) => index),
    ]..shuffle(_random);
    _open.clear();
    _matched.clear();
    _moves = 0;
    _locked = false;
    _recorded = false;
    if (mounted) setState(() {});
  }

  void _flip(int index) {
    if (_locked || _matched.contains(index) || _open.contains(index)) return;
    setState(() => _open.add(index));
    if (_open.length != 2) return;
    _moves++;
    final first = _open[0];
    final second = _open[1];
    if (_cards[first] == _cards[second]) {
      setState(() {
        _matched.addAll([first, second]);
        _open.clear();
      });
      if (_matched.length == _cards.length) {
        if (_best == 0 || _moves < _best) {
          _best = _moves;
          unawaited(
            gameStats.saveLowerBest(widget.definition.storageKey, _best),
          );
        }
        if (!_recorded) {
          _recorded = true;
          unawaited(gameStats.recordPlay(widget.definition.storageKey));
        }
        if (mounted) setState(() {});
      }
    } else {
      _locked = true;
      final token = _roundToken;
      Future.delayed(const Duration(milliseconds: 650), () {
        if (!mounted || token != _roundToken) return;
        setState(() {
          _open.clear();
          _locked = false;
        });
      });
    }
    if (mounted) setState(() {});
  }

  int get _stars =>
      _moves <= _pairs + 2 ? 3 : (_moves <= (_pairs * 1.8).round() ? 2 : 1);

  @override
  Widget build(BuildContext context) {
    final accent = widget.definition.accent;
    final complete = _matched.length == _cards.length;
    return GameScaffold(
      definition: widget.definition,
      onReset: _newBoard,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 18),
        child: Column(
          children: [
            GameStatRow(
              children: [
                GameStat(label: 'Moves', value: '$_moves', accent: accent),
                GameStat(
                  label: 'Pairs',
                  value: '${_matched.length ~/ 2}/$_pairs',
                  accent: const Color(0xFF00FF88),
                ),
                GameStat(
                  label: 'Best',
                  value: _best == 0 ? '—' : '$_best',
                  accent: const Color(0xFFFFCC00),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final count in [6, 8, 12]) ...[
                    GameChip(
                      label: '$count PAIRS',
                      selected: _pairs == count,
                      accent: accent,
                      onTap: () {
                        _pairs = count;
                        _newBoard();
                      },
                    ),
                    const SizedBox(width: 8),
                  ],
                ],
              ),
            ),
            if (complete) ...[
              const SizedBox(height: 10),
              Text(
                'BOARD CLEARED',
                style: GlassTextStyles.labelLarge.copyWith(
                  color: const Color(0xFF00FF88),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(
                  3,
                  (index) => Icon(
                    Icons.star_rounded,
                    size: 25,
                    color: index < _stars ? Colors.amber : Colors.white24,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 10),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  const columns = 4;
                  final rows = (_cards.length / columns).ceil();
                  final size = math.min(
                    constraints.maxWidth,
                    constraints.maxHeight * columns / rows,
                  );
                  return Center(
                    child: SizedBox(
                      width: size,
                      height: size * rows / columns,
                      child: GridView.builder(
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 4,
                              mainAxisSpacing: 6,
                              crossAxisSpacing: 6,
                            ),
                        itemCount: _cards.length,
                        itemBuilder: (context, index) {
                          final visible =
                              _open.contains(index) || _matched.contains(index);
                          return Semantics(
                            button: true,
                            label:
                                visible
                                    ? 'Card ${index + 1}, revealed'
                                    : 'Card ${index + 1}, hidden',
                            onTap: () => _flip(index),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(13),
                              onTap: () => _flip(index),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 220),
                                decoration: BoxDecoration(
                                  color:
                                      visible
                                          ? accent.withValues(alpha: 0.2)
                                          : Colors.white.withValues(
                                            alpha: 0.06,
                                          ),
                                  borderRadius: BorderRadius.circular(13),
                                  border: Border.all(
                                    color:
                                        visible
                                            ? accent
                                            : Colors.white.withValues(
                                              alpha: 0.14,
                                            ),
                                    width: visible ? 1.5 : 1,
                                  ),
                                ),
                                child: Center(
                                  child:
                                      visible
                                          ? Icon(
                                            _symbols[_cards[index]],
                                            size: 25,
                                            color: accent,
                                          )
                                          : const Icon(
                                            Icons.question_mark_rounded,
                                            size: 22,
                                            color: Colors.white38,
                                          ),
                                ),
                              ),
                            ),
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
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// REFLEX
// -----------------------------------------------------------------------------

class ReflexGame extends StatefulWidget {
  final GameDefinition definition;

  const ReflexGame({super.key, required this.definition});

  @override
  State<ReflexGame> createState() => _ReflexGameState();
}

class _ReflexGameState extends State<ReflexGame>
    with GameLifecycleState<ReflexGame> {
  final _random = math.Random();
  Timer? _clock;
  Timer? _decay;
  int _active = 0;
  int _bomb = -1;
  bool _golden = false;
  int _score = 0;
  int _combo = 0;
  int _seconds = 30;
  int _difficulty = 1;
  double _progress = 1;
  bool _running = false;
  bool _recorded = false;

  static const _names = ['EASY', 'NORMAL', 'HARD'];

  @override
  void initState() {
    super.initState();
    _newRound();
  }

  @override
  void dispose() {
    _clock?.cancel();
    _decay?.cancel();
    super.dispose();
  }

  @override
  void onGamePaused() {
    _clock?.cancel();
    _decay?.cancel();
    _clock = null;
    _decay = null;
  }

  @override
  void onGameResumed() {
    if (_running && _clock == null && _decay == null) _startTimers();
  }

  void _newRound({bool start = true}) {
    _clock?.cancel();
    _decay?.cancel();
    _score = 0;
    _combo = 0;
    _seconds = 30;
    _running = start;
    _recorded = false;
    _pickTarget();
    if (start) _startTimers();
    if (mounted) setState(() {});
  }

  void _startTimers() {
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || !_running) return;
      setState(() => _seconds--);
      if (_seconds <= 0) _finish();
    });
    _decay = Timer.periodic(const Duration(milliseconds: 40), (_) {
      if (!mounted || !_running) return;
      setState(() {
        _progress -= [0.018, 0.025, 0.034][_difficulty];
        if (_progress <= 0) {
          _combo = 0;
          _pickTarget();
        }
      });
    });
  }

  void _pickTarget() {
    _active = _random.nextInt(9);
    _golden = _random.nextDouble() < 0.14;
    _bomb = -1;
    if (_random.nextDouble() < 0.2) {
      do {
        _bomb = _random.nextInt(9);
      } while (_bomb == _active);
    }
    _progress = 1;
  }

  void _tap(int index) {
    if (!_running) return;
    if (index == _bomb) {
      setState(() {
        _score = math.max(0, _score - 3);
        _combo = 0;
        _pickTarget();
      });
      return;
    }
    if (index != _active) return;
    setState(() {
      _combo++;
      final multiplier = 1 + (_combo ~/ 5);
      _score += (_golden ? 3 : 1) * multiplier;
      _pickTarget();
    });
  }

  void _finish() {
    if (!_running) return;
    _running = false;
    _clock?.cancel();
    _decay?.cancel();
    if (!_recorded) {
      _recorded = true;
      unawaited(gameStats.recordPlay(widget.definition.storageKey));
      unawaited(gameStats.saveBest(widget.definition.storageKey, _score));
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final accent = widget.definition.accent;
    return GameScaffold(
      definition: widget.definition,
      onReset: () => _newRound(),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 18),
        child: Column(
          children: [
            GameStatRow(
              children: [
                GameStat(label: 'Score', value: '$_score', accent: accent),
                GameStat(
                  label: 'Time',
                  value: '$_seconds s',
                  accent: const Color(0xFFFFCC00),
                ),
                GameStat(
                  label: 'Combo',
                  value: 'x$_combo',
                  accent: const Color(0xFF00FF88),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var index = 0; index < _names.length; index++) ...[
                  GameChip(
                    label: _names[index],
                    selected: _difficulty == index,
                    accent: accent,
                    onTap: () {
                      _difficulty = index;
                      _newRound();
                    },
                  ),
                  if (index < _names.length - 1) const SizedBox(width: 8),
                ],
              ],
            ),
            const SizedBox(height: 10),
            LinearProgressIndicator(
              value: _running ? _progress : 0,
              minHeight: 5,
              borderRadius: BorderRadius.circular(5),
              color: _golden ? Colors.amber : accent,
              backgroundColor: Colors.white12,
            ),
            const SizedBox(height: 10),
            Text(
              _running
                  ? (_golden ? 'GOLD TARGET  ·  +3' : 'TAP THE LIT TARGET')
                  : (_seconds == 0 ? 'RUN COMPLETE' : 'READY WHEN YOU ARE'),
              style: GlassTextStyles.labelSmall.copyWith(
                color: _golden ? Colors.amber : Colors.white60,
              ),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: Center(
                child: AspectRatio(
                  aspectRatio: 1,
                  child: GridView.builder(
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 3,
                          mainAxisSpacing: 10,
                          crossAxisSpacing: 10,
                        ),
                    itemCount: 9,
                    itemBuilder: (context, index) {
                      final active = _running && index == _active;
                      final bomb = _running && index == _bomb;
                      return InkWell(
                        borderRadius: BorderRadius.circular(22),
                        onTap: () => _tap(index),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 130),
                          decoration: BoxDecoration(
                            color:
                                active
                                    ? (_golden ? Colors.amber : accent)
                                    : bomb
                                    ? Colors.redAccent.withValues(alpha: 0.3)
                                    : Colors.white.withValues(alpha: 0.05),
                            borderRadius: BorderRadius.circular(22),
                            border: Border.all(
                              color:
                                  active
                                      ? Colors.white
                                      : bomb
                                      ? Colors.redAccent
                                      : Colors.white12,
                              width: active ? 2 : 1,
                            ),
                            boxShadow:
                                active
                                    ? [
                                      BoxShadow(
                                        color: (_golden ? Colors.amber : accent)
                                            .withValues(alpha: 0.55),
                                        blurRadius: 22,
                                      ),
                                    ]
                                    : null,
                          ),
                          child: Center(
                            child:
                                bomb
                                    ? const Icon(
                                      Icons.close_rounded,
                                      color: Colors.redAccent,
                                      size: 28,
                                    )
                                    : active
                                    ? Icon(
                                      _golden
                                          ? Icons.star_rounded
                                          : Icons.touch_app_rounded,
                                      color: Colors.black,
                                      size: 28,
                                    )
                                    : null,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
            GameAction(
              label: _running ? 'Finish run' : 'Start run',
              icon: _running ? Icons.stop_rounded : Icons.play_arrow_rounded,
              onPressed: _running ? _finish : () => _newRound(),
              accent: accent,
            ),
          ],
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// SPACE ORBIT
// -----------------------------------------------------------------------------

class SpaceOrbitGame extends StatefulWidget {
  final GameDefinition definition;

  const SpaceOrbitGame({super.key, required this.definition});

  @override
  State<SpaceOrbitGame> createState() => _SpaceOrbitGameState();
}

// Keep the original physics step, but present at most once per display frame.
class _GameClock extends ChangeNotifier {
  _GameClock(this.step);
  final VoidCallback step;
  late final _ticker = Ticker(_tick);
  int _last = 0;
  int _carry = 0;

  void start() {
    if (_ticker.isActive) return;
    _last = 0;
    _ticker.start();
  }

  void stop({bool reset = false}) {
    _ticker.stop();
    if (reset) _carry = 0;
  }

  void _tick(Duration elapsed) {
    _carry += (elapsed.inMicroseconds - _last).clamp(0, 90000);
    _last = elapsed.inMicroseconds;
    if (_carry < 30000) return;
    while (_ticker.isActive && _carry >= 30000) {
      _carry -= 30000;
      step();
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }
}

class _SpaceOrbitGameState extends State<SpaceOrbitGame>
    with GameLifecycleState<SpaceOrbitGame> {
  final _random = math.Random();
  late final _clock = _GameClock(_update);
  int _spawnMs = 0;
  final _bullets = <_OrbitBullet>[];
  final _enemies = <_OrbitEnemy>[];
  double _shipX = 0.5;
  int _score = 0;
  int _lives = 3;
  int _wave = 1;
  bool _running = false;
  bool _recorded = false;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  void onGamePaused() {
    _clock.stop();
  }

  @override
  void onGameResumed() {
    if (_running) _clock.start();
  }

  void _start() {
    _clock.stop(reset: true);
    _spawnMs = 0;
    _bullets.clear();
    _enemies.clear();
    _shipX = 0.5;
    _score = 0;
    _lives = 3;
    _wave = 1;
    _running = true;
    _recorded = false;
    if (!gameAppPaused) _clock.start();
    _spawnEnemy();
    if (mounted) setState(() {});
  }

  void _spawnEnemy() {
    if (!_running) return;
    _enemies.add(
      _OrbitEnemy(
        x: 0.08 + _random.nextDouble() * 0.84,
        y: -0.1,
        speed: 0.0025 + _random.nextDouble() * 0.002 + (_wave * 0.00015),
        kind: _random.nextInt(3),
      ),
    );
  }

  void _shoot() {
    if (!_running) return;
    _bullets.add(_OrbitBullet(x: _shipX, y: 0.86));
  }

  void _update() {
    if (!mounted || !_running) return;
    final previous = (_score, _lives);
    _spawnMs += 30;
    if (_spawnMs >= 850) {
      _spawnMs -= 850;
      _spawnEnemy();
    }
    for (final bullet in _bullets) {
      bullet.y -= 0.018;
    }
    for (final enemy in _enemies) {
      enemy.y += enemy.speed;
    }
    _bullets.removeWhere((bullet) => bullet.y < -0.1);
    for (var enemyIndex = _enemies.length - 1; enemyIndex >= 0; enemyIndex--) {
      final enemy = _enemies[enemyIndex];
      if (enemy.y > 1.08) {
        _enemies.removeAt(enemyIndex);
        _lives--;
        if (_lives <= 0) {
          _finish();
          return;
        }
        continue;
      }
      for (
        var bulletIndex = _bullets.length - 1;
        bulletIndex >= 0;
        bulletIndex--
      ) {
        final bullet = _bullets[bulletIndex];
        if ((bullet.x - enemy.x).abs() < 0.075 &&
            (bullet.y - enemy.y).abs() < 0.075) {
          _bullets.removeAt(bulletIndex);
          _enemies.removeAt(enemyIndex);
          _score += 10 + enemy.kind * 5;
          _wave = 1 + (_score ~/ 100);
          break;
        }
      }
    }
    if (previous != (_score, _lives)) setState(() {});
  }

  void _finish() {
    if (!_running) return;
    _running = false;
    _clock.stop();
    if (!_recorded) {
      _recorded = true;
      unawaited(gameStats.recordPlay(widget.definition.storageKey));
      unawaited(gameStats.saveBest(widget.definition.storageKey, _score));
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final accent = widget.definition.accent;
    return GameScaffold(
      definition: widget.definition,
      onReset: _start,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 18),
        child: Column(
          children: [
            GameStatRow(
              children: [
                GameStat(label: 'Score', value: '$_score', accent: accent),
                GameStat(
                  label: 'Wave',
                  value: '$_wave',
                  accent: const Color(0xFF00FFE0),
                ),
                GameStat(
                  label: 'Lives',
                  value: '$_lives',
                  accent: Colors.redAccent,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Expanded(
              child: Center(
                child: AspectRatio(
                  aspectRatio: 0.72,
                  child: GestureDetector(
                    onTap: _shoot,
                    onPanUpdate:
                        (details) => setState(
                          () =>
                              _shipX = (_shipX + details.delta.dx / 260).clamp(
                                0.08,
                                0.92,
                              ),
                        ),
                    child: GamePanel(
                      padding: EdgeInsets.zero,
                      radius: 22,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          RepaintBoundary(
                            child: CustomPaint(
                              painter: _OrbitPainter(
                                repaint: _clock,
                                bullets: _bullets,
                                enemies: _enemies,
                                shipX: _shipX,
                                accent: accent,
                              ),
                            ),
                          ),
                          if (!_running)
                            Center(
                              child: GameAction(
                                label: _lives == 0 ? 'Run again' : 'Launch',
                                icon: Icons.play_arrow_rounded,
                                onPressed: _start,
                                accent: accent,
                              ),
                            ),
                          Positioned(
                            left: 14,
                            top: 14,
                            child: Text(
                              _running
                                  ? 'DRAG TO MOVE  ·  TAP TO FIRE'
                                  : 'ORBIT LOST',
                              style: GlassTextStyles.labelSmall.copyWith(
                                color: accent,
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
            const SizedBox(height: 10),
            Text(
              'Drones breach from above. Keep the orbit clear.',
              style: GlassTextStyles.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _OrbitBullet {
  double x;
  double y;

  _OrbitBullet({required this.x, required this.y});
}

class _OrbitEnemy {
  double x;
  double y;
  final double speed;
  final int kind;

  _OrbitEnemy({
    required this.x,
    required this.y,
    required this.speed,
    required this.kind,
  });
}

class _OrbitPainter extends CustomPainter {
  final List<_OrbitBullet> bullets;
  final List<_OrbitEnemy> enemies;
  final double shipX;
  final Color accent;

  const _OrbitPainter({
    required super.repaint,
    required this.bullets,
    required this.enemies,
    required this.shipX,
    required this.accent,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final background = Paint()..color = const Color(0xFF050316);
    canvas.drawRect(Offset.zero & size, background);
    final stars = Paint()..color = Colors.white.withValues(alpha: 0.18);
    for (var index = 0; index < 55; index++) {
      final x = (index * 71 % 100) / 100 * size.width;
      final y = (index * 43 % 100) / 100 * size.height;
      canvas.drawCircle(Offset(x, y), index.isEven ? 1.1 : 0.6, stars);
    }
    final bulletPaint =
        Paint()
          ..color = const Color(0xFF00FFE0)
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round;
    for (final bullet in bullets) {
      final x = bullet.x * size.width;
      final y = bullet.y * size.height;
      canvas.drawLine(Offset(x, y), Offset(x, y + 12), bulletPaint);
    }
    for (final enemy in enemies) {
      final center = Offset(enemy.x * size.width, enemy.y * size.height);
      final color =
          [Colors.redAccent, Colors.orangeAccent, Colors.purpleAccent][enemy
              .kind];
      final paint =
          Paint()
            ..color = color
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.5;
      canvas.drawCircle(center, 14 + enemy.kind * 2.5, paint);
      canvas.drawCircle(center, 4.0 + enemy.kind, Paint()..color = color);
    }
    final ship =
        Path()
          ..moveTo(shipX * size.width, size.height * 0.82)
          ..lineTo(shipX * size.width - 18, size.height * 0.88)
          ..lineTo(shipX * size.width, size.height * 0.86)
          ..lineTo(shipX * size.width + 18, size.height * 0.88)
          ..close();
    canvas.drawPath(ship, Paint()..color = accent);
    canvas.drawCircle(
      Offset(shipX * size.width, size.height * 0.85),
      4,
      Paint()..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(covariant _OrbitPainter oldDelegate) => true;
}

// -----------------------------------------------------------------------------
// FLAPPY JET
// -----------------------------------------------------------------------------

class FlappyJetGame extends StatefulWidget {
  final GameDefinition definition;

  const FlappyJetGame({super.key, required this.definition});

  @override
  State<FlappyJetGame> createState() => _FlappyJetGameState();
}

class _FlappyJetGameState extends State<FlappyJetGame>
    with GameLifecycleState<FlappyJetGame> {
  final _random = math.Random();
  late final _clock = _GameClock(_update);
  final _pipes = <_FlappyPipe>[];
  double _birdY = 0.5;
  double _velocity = 0;
  int _score = 0;
  int _best = 0;
  bool _started = false;
  bool _gameOver = false;
  bool _recorded = false;

  @override
  void initState() {
    super.initState();
    _best = gameStats.best(widget.definition.storageKey);
    _reset();
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  void onGamePaused() {
    _clock.stop();
  }

  @override
  void onGameResumed() {
    if (_started && !_gameOver) _clock.start();
  }

  void _reset() {
    _clock.stop(reset: true);
    _pipes
      ..clear()
      ..add(_newPipe(1.2));
    _birdY = 0.48;
    _velocity = 0;
    _score = 0;
    _started = false;
    _gameOver = false;
    _recorded = false;
    if (mounted) setState(() {});
  }

  _FlappyPipe _newPipe(double x) =>
      _FlappyPipe(x: x, gap: 0.28 + _random.nextDouble() * 0.34, passed: false);

  void _flap() {
    if (_gameOver) {
      _reset();
      return;
    }
    if (!_started) {
      _started = true;
      if (!gameAppPaused) _clock.start();
      setState(() {});
    }
    _velocity = -0.032;
  }

  void _update() {
    if (!mounted || !_started || _gameOver) return;
    _velocity += 0.0026;
    _birdY += _velocity;
    final speed = 0.006 + (_score * 0.00015).clamp(0, 0.003);
    for (final pipe in _pipes) {
      pipe.x -= speed;
    }
    if (_pipes.last.x < 0.5) _pipes.add(_newPipe(1.12));
    _pipes.removeWhere((pipe) => pipe.x < -0.25);
    for (final pipe in _pipes) {
      final horizontallyClose = pipe.x + 0.14 > 0.16 && pipe.x < 0.23;
      final top = pipe.gap - 0.18;
      final bottom = pipe.gap + 0.18;
      if (horizontallyClose && (_birdY < top || _birdY > bottom)) {
        _finish();
        return;
      }
      if (!pipe.passed && pipe.x + 0.14 <= 0.16) {
        pipe.passed = true;
        setState(() => _score++);
      }
    }
    if (_birdY < 0.04 || _birdY > 0.9) {
      _finish();
      return;
    }
  }

  void _finish() {
    if (_gameOver) return;
    _gameOver = true;
    _clock.stop();
    if (!_recorded) {
      _recorded = true;
      unawaited(gameStats.recordPlay(widget.definition.storageKey));
      unawaited(gameStats.saveBest(widget.definition.storageKey, _score));
      if (_score > _best) _best = _score;
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final accent = widget.definition.accent;
    return GameScaffold(
      definition: widget.definition,
      onReset: _reset,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 18),
        child: Column(
          children: [
            GameStatRow(
              children: [
                GameStat(label: 'Score', value: '$_score', accent: accent),
                GameStat(
                  label: 'Best',
                  value: '$_best',
                  accent: const Color(0xFFFFCC00),
                ),
                GameStat(
                  label: 'Status',
                  value:
                      _gameOver
                          ? 'CRASH'
                          : _started
                          ? 'FLY'
                          : 'READY',
                  accent:
                      _gameOver ? Colors.redAccent : const Color(0xFF00FF88),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Expanded(
              child: Center(
                child: AspectRatio(
                  aspectRatio: 0.65,
                  child: GestureDetector(
                    onTap: _flap,
                    child: GamePanel(
                      padding: EdgeInsets.zero,
                      radius: 22,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          RepaintBoundary(
                            child: CustomPaint(
                              painter: _FlappyPainter(
                                repaint: _clock,
                                birdY: () => _birdY,
                                pipes: _pipes,
                                accent: accent,
                              ),
                            ),
                          ),
                          if (!_started || _gameOver)
                            Center(
                              child: GameAction(
                                label: _gameOver ? 'Fly again' : 'Tap to fly',
                                icon:
                                    _gameOver
                                        ? Icons.refresh_rounded
                                        : Icons.flight_takeoff_rounded,
                                onPressed: _flap,
                                accent: accent,
                              ),
                            ),
                          Positioned(
                            top: 14,
                            left: 14,
                            child: Text(
                              _gameOver ? 'RUN ENDED' : 'TAP ANYWHERE TO FLAP',
                              style: GlassTextStyles.labelSmall.copyWith(
                                color: accent,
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
            const SizedBox(height: 10),
            Text(
              'The gates narrow as your run grows.',
              style: GlassTextStyles.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _FlappyPipe {
  double x;
  final double gap;
  bool passed;

  _FlappyPipe({required this.x, required this.gap, required this.passed});
}

class _FlappyPainter extends CustomPainter {
  final double Function() birdY;
  final List<_FlappyPipe> pipes;
  final Color accent;

  const _FlappyPainter({
    required super.repaint,
    required this.birdY,
    required this.pipes,
    required this.accent,
  });

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFF08172A),
    );
    final stars = Paint()..color = Colors.white.withValues(alpha: 0.18);
    for (var index = 0; index < 28; index++) {
      canvas.drawCircle(
        Offset(
          (index * 41 % 100) / 100 * size.width,
          (index * 67 % 82) / 100 * size.height,
        ),
        1,
        stars,
      );
    }
    final pipePaint = Paint()..color = const Color(0xFF00A86B);
    for (final pipe in pipes) {
      final x = pipe.x * size.width;
      final gapTop = (pipe.gap - 0.18) * size.height;
      final gapBottom = (pipe.gap + 0.18) * size.height;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, 0, 42, gapTop),
          const Radius.circular(7),
        ),
        pipePaint,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, gapBottom, 42, size.height - gapBottom),
          const Radius.circular(7),
        ),
        pipePaint,
      );
      canvas.drawRect(
        Rect.fromLTWH(x - 5, gapTop - 10, 52, 10),
        Paint()..color = const Color(0xFF00FF88),
      );
      canvas.drawRect(
        Rect.fromLTWH(x - 5, gapBottom, 52, 10),
        Paint()..color = const Color(0xFF00FF88),
      );
    }
    final center = Offset(size.width * 0.2, size.height * birdY());
    final jet =
        Path()
          ..moveTo(center.dx + 17, center.dy)
          ..lineTo(center.dx - 10, center.dy - 11)
          ..lineTo(center.dx - 4, center.dy)
          ..lineTo(center.dx - 10, center.dy + 11)
          ..close();
    canvas.drawPath(jet, Paint()..color = accent);
    canvas.drawCircle(center, 3, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant _FlappyPainter oldDelegate) => true;
}

// -----------------------------------------------------------------------------
// 2048
// -----------------------------------------------------------------------------

enum _SlideDirection { left, right, up, down }

class Tile2048Game extends StatefulWidget {
  final GameDefinition definition;

  const Tile2048Game({super.key, required this.definition});

  @override
  State<Tile2048Game> createState() => _Tile2048GameState();
}

class _Tile2048GameState extends State<Tile2048Game> {
  final _random = math.Random();
  List<int> _tiles = List.filled(16, 0);
  List<int>? _undoTiles;
  int _score = 0;
  int _undoScore = 0;
  int _best = 0;
  bool _won = false;
  bool _over = false;
  bool _recorded = false;

  @override
  void initState() {
    super.initState();
    _best = gameStats.best(widget.definition.storageKey);
    _reset();
  }

  void _reset() {
    _tiles = List.filled(16, 0);
    _undoTiles = null;
    _score = 0;
    _won = false;
    _over = false;
    _recorded = false;
    _spawn();
    _spawn();
    if (mounted) setState(() {});
  }

  void _spawn() {
    final open = [
      for (var index = 0; index < 16; index++)
        if (_tiles[index] == 0) index,
    ];
    if (open.isEmpty) return;
    _tiles[open[_random.nextInt(open.length)]] =
        _random.nextDouble() < 0.9 ? 2 : 4;
  }

  List<int> _mergeLine(List<int> line) {
    final values = line.where((value) => value != 0).toList();
    final merged = <int>[];
    for (var index = 0; index < values.length; index++) {
      if (index + 1 < values.length && values[index] == values[index + 1]) {
        final value = values[index] * 2;
        merged.add(value);
        _score += value;
        index++;
      } else {
        merged.add(values[index]);
      }
    }
    return [...merged, ...List.filled(4 - merged.length, 0)];
  }

  void _move(_SlideDirection direction) {
    if (_over) return;
    final before = [..._tiles];
    final beforeScore = _score;
    final next = List.filled(16, 0);
    for (var line = 0; line < 4; line++) {
      final values = switch (direction) {
        _SlideDirection.left => [
          for (var col = 0; col < 4; col++) _tiles[line * 4 + col],
        ],
        _SlideDirection.right => [
          for (var col = 3; col >= 0; col--) _tiles[line * 4 + col],
        ],
        _SlideDirection.up => [
          for (var row = 0; row < 4; row++) _tiles[row * 4 + line],
        ],
        _SlideDirection.down => [
          for (var row = 3; row >= 0; row--) _tiles[row * 4 + line],
        ],
      };
      final merged = _mergeLine(values);
      for (var offset = 0; offset < 4; offset++) {
        final value =
            direction == _SlideDirection.right ||
                    direction == _SlideDirection.down
                ? merged[3 - offset]
                : merged[offset];
        final target = switch (direction) {
          _SlideDirection.left => line * 4 + offset,
          _SlideDirection.right => line * 4 + (3 - offset),
          _SlideDirection.up => offset * 4 + line,
          _SlideDirection.down => (3 - offset) * 4 + line,
        };
        next[target] = value;
      }
    }
    if (_same(before, next)) {
      _score = beforeScore;
      return;
    }
    _undoTiles = before;
    _undoScore = beforeScore;
    _tiles = next;
    _spawn();
    _best = math.max(_best, _score);
    unawaited(gameStats.saveBest(widget.definition.storageKey, _best));
    if (_tiles.contains(2048)) _won = true;
    _over = !_canMove();
    if (_over && !_recorded) {
      _recorded = true;
      unawaited(gameStats.recordPlay(widget.definition.storageKey));
    }
    setState(() {});
  }

  bool _canMove() {
    if (_tiles.contains(0)) return true;
    for (var row = 0; row < 4; row++) {
      for (var col = 0; col < 4; col++) {
        final index = row * 4 + col;
        if (col < 3 && _tiles[index] == _tiles[index + 1]) return true;
        if (row < 3 && _tiles[index] == _tiles[index + 4]) return true;
      }
    }
    return false;
  }

  bool _same(List<int> first, List<int> second) {
    for (var index = 0; index < first.length; index++) {
      if (first[index] != second[index]) return false;
    }
    return true;
  }

  void _undo() {
    if (_undoTiles == null) return;
    _tiles = _undoTiles!;
    _score = _undoScore;
    _undoTiles = null;
    _over = false;
    setState(() {});
  }

  Color _tileColor(int value, Color accent) {
    if (value == 0) return Colors.white.withValues(alpha: 0.05);
    final colors = [
      accent,
      const Color(0xFF00FFE0),
      const Color(0xFFFFA500),
      const Color(0xFFFF2E93),
      const Color(0xFF80FF00),
    ];
    return colors[(value.bitLength - 2).clamp(0, colors.length - 1)].withValues(
      alpha: 0.2 + (math.min(value, 2048) / 2048) * 0.55,
    );
  }

  @override
  Widget build(BuildContext context) {
    final accent = widget.definition.accent;
    return GameScaffold(
      definition: widget.definition,
      onReset: _reset,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 18),
        child: Column(
          children: [
            GameStatRow(
              children: [
                GameStat(label: 'Score', value: '$_score', accent: accent),
                GameStat(
                  label: 'Best',
                  value: '$_best',
                  accent: const Color(0xFFFFCC00),
                ),
                GameStat(
                  label: 'Board',
                  value:
                      _over
                          ? 'FULL'
                          : _won
                          ? '2048!'
                          : 'LIVE',
                  accent: _over ? Colors.redAccent : const Color(0xFF00FF88),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Expanded(
              child: Center(
                child: GestureDetector(
                  onHorizontalDragEnd: (details) {
                    if ((details.primaryVelocity ?? 0) > 0) {
                      _move(_SlideDirection.right);
                    } else {
                      _move(_SlideDirection.left);
                    }
                  },
                  onVerticalDragEnd: (details) {
                    if ((details.primaryVelocity ?? 0) > 0) {
                      _move(_SlideDirection.down);
                    } else {
                      _move(_SlideDirection.up);
                    }
                  },
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: GamePanel(
                      padding: const EdgeInsets.all(7),
                      radius: 19,
                      child: GridView.builder(
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 4,
                              mainAxisSpacing: 7,
                              crossAxisSpacing: 7,
                            ),
                        itemCount: 16,
                        itemBuilder: (context, index) {
                          final value = _tiles[index];
                          return AnimatedContainer(
                            duration: const Duration(milliseconds: 130),
                            decoration: BoxDecoration(
                              color: _tileColor(value, accent),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color:
                                    value == 0
                                        ? Colors.white10
                                        : accent.withValues(alpha: 0.45),
                              ),
                            ),
                            child: Center(
                              child: Text(
                                value == 0 ? '' : '$value',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w900,
                                  fontSize: value > 999 ? 22 : 28,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (_won || _over) ...[
              const SizedBox(height: 8),
              Text(
                _over ? 'NO MORE MOVES' : 'YOU REACHED 2048',
                style: GlassTextStyles.labelLarge.copyWith(
                  color: _over ? Colors.redAccent : const Color(0xFF00FF88),
                ),
              ),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: GameAction(
                    label: 'Undo',
                    icon: Icons.undo_rounded,
                    onPressed: _undoTiles == null ? null : _undo,
                    accent: accent,
                    filled: false,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: GameAction(
                    label: 'New board',
                    icon: Icons.refresh_rounded,
                    onPressed: _reset,
                    accent: accent,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Swipe in any direction. Reach 2048 or keep climbing.',
              style: GlassTextStyles.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
