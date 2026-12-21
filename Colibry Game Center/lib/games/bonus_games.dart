import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:zenith_ui/zenith_ui.dart';

import '../models/game_definition.dart';
import '../services/game_stats_service.dart';
import '../screens/game_screen.dart';
import '../ui/game_widgets.dart';

// -----------------------------------------------------------------------------
// MINESWEEPER
// -----------------------------------------------------------------------------

class MinesweeperGame extends StatefulWidget {
  final GameDefinition definition;

  const MinesweeperGame({super.key, required this.definition});

  @override
  State<MinesweeperGame> createState() => _MinesweeperGameState();
}

class _MinesweeperGameState extends State<MinesweeperGame>
    with GameLifecycleState<MinesweeperGame> {
  static const _size = 9;
  static const _mineCount = 10;
  final _random = math.Random();
  List<bool> _mines = List.filled(_size * _size, false);
  List<int> _numbers = List.filled(_size * _size, 0);
  final _revealed = <int>{};
  final _flagged = <int>{};
  Timer? _timer;
  int _seconds = 0;
  bool _started = false;
  bool _won = false;
  bool _lost = false;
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
    if (_started && !_won && !_lost && _timer == null) _startClock();
  }

  void _reset() {
    _timer?.cancel();
    _mines = List.filled(_size * _size, false);
    _numbers = List.filled(_size * _size, 0);
    _revealed.clear();
    _flagged.clear();
    _seconds = 0;
    _started = false;
    _won = false;
    _lost = false;
    _recorded = false;
    if (mounted) setState(() {});
  }

  Iterable<int> _neighbors(int index) sync* {
    final row = index ~/ _size;
    final col = index % _size;
    for (var rowOffset = -1; rowOffset <= 1; rowOffset++) {
      for (var colOffset = -1; colOffset <= 1; colOffset++) {
        if (rowOffset == 0 && colOffset == 0) continue;
        final nextRow = row + rowOffset;
        final nextCol = col + colOffset;
        if (nextRow >= 0 &&
            nextRow < _size &&
            nextCol >= 0 &&
            nextCol < _size) {
          yield nextRow * _size + nextCol;
        }
      }
    }
  }

  void _plant(int safeIndex) {
    final forbidden = {safeIndex, ..._neighbors(safeIndex)};
    final candidates = [
      for (var index = 0; index < _size * _size; index++)
        if (!forbidden.contains(index)) index,
    ]..shuffle(_random);
    for (final index in candidates.take(_mineCount)) {
      _mines[index] = true;
    }
    for (var index = 0; index < _numbers.length; index++) {
      _numbers[index] =
          _neighbors(index).where((neighbor) => _mines[neighbor]).length;
    }
  }

  void _startClock() {
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || !_started || _won || _lost) return;
      setState(() => _seconds++);
    });
  }

  void _reveal(int index) {
    if (_won ||
        _lost ||
        _flagged.contains(index) ||
        _revealed.contains(index)) {
      return;
    }
    if (!_started) {
      _started = true;
      _plant(index);
      _startClock();
    }
    if (_mines[index]) {
      _lost = true;
      _revealed.add(index);
      _timer?.cancel();
      _finishRun(false);
      setState(() {});
      return;
    }
    final queue = <int>[index];
    while (queue.isNotEmpty) {
      final current = queue.removeLast();
      if (_revealed.contains(current) ||
          _flagged.contains(current) ||
          _mines[current]) {
        continue;
      }
      _revealed.add(current);
      if (_numbers[current] == 0) {
        queue.addAll(
          _neighbors(
            current,
          ).where((neighbor) => !_revealed.contains(neighbor)),
        );
      }
    }
    const safeCount = _size * _size - _mineCount;
    if (_revealed.length >= safeCount) {
      _won = true;
      _timer?.cancel();
      _finishRun(true);
    }
    setState(() {});
  }

  void _flag(int index) {
    if (_won || _lost || _revealed.contains(index)) return;
    setState(() {
      if (_flagged.contains(index)) {
        _flagged.remove(index);
      } else if (_flagged.length < _mineCount) {
        _flagged.add(index);
      }
    });
  }

  void _finishRun(bool won) {
    if (_recorded) return;
    _recorded = true;
    unawaited(gameStats.recordPlay(widget.definition.storageKey));
    if (won) {
      unawaited(
        gameStats.saveBest(
          widget.definition.storageKey,
          math.max(1, 1000 - _seconds),
        ),
      );
    }
  }

  Color _numberColor(int number) =>
      [
        Colors.transparent,
        const Color(0xFF00E5FF),
        const Color(0xFF00FF88),
        Colors.orangeAccent,
        Colors.redAccent,
        Colors.purpleAccent,
      ][number.clamp(0, 5)];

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
                GameStat(
                  label: 'Mines',
                  value: '${_mineCount - _flagged.length}',
                  accent: accent,
                ),
                GameStat(
                  label: 'Time',
                  value: formatTime(_seconds),
                  accent: const Color(0xFFFFCC00),
                ),
                GameStat(
                  label: 'Status',
                  value:
                      _won
                          ? 'CLEAR'
                          : _lost
                          ? 'BOOM'
                          : 'LIVE',
                  accent: _lost ? Colors.redAccent : const Color(0xFF00FF88),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              _won
                  ? 'FIELD CLEARED'
                  : _lost
                  ? 'A mine was triggered'
                  : 'Tap to reveal  ·  long-press to flag',
              style: GlassTextStyles.bodyMedium.copyWith(
                color: _lost ? Colors.redAccent : Colors.white70,
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: Center(
                child: AspectRatio(
                  aspectRatio: 1,
                  child: GamePanel(
                    padding: const EdgeInsets.all(5),
                    radius: 18,
                    child: GridView.builder(
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: _size,
                            mainAxisSpacing: 3,
                            crossAxisSpacing: 3,
                          ),
                      itemCount: _size * _size,
                      itemBuilder: (context, index) {
                        final visible =
                            _revealed.contains(index) || _lost && _mines[index];
                        final label =
                            visible
                                ? _mines[index]
                                    ? 'Mine'
                                    : _numbers[index] == 0
                                    ? 'Revealed empty cell'
                                    : '${_numbers[index]} adjacent mines'
                                : _flagged.contains(index)
                                ? 'Flagged cell'
                                : 'Hidden cell';
                        return Semantics(
                          button: true,
                          label: label,
                          onTap: () => _reveal(index),
                          onLongPress: () => _flag(index),
                          child: GestureDetector(
                            onTap: () => _reveal(index),
                            onLongPress: () => _flag(index),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 120),
                              decoration: BoxDecoration(
                                color:
                                    visible
                                        ? Colors.white.withValues(alpha: 0.08)
                                        : accent.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(5),
                                border: Border.all(
                                  color:
                                      visible
                                          ? Colors.white12
                                          : accent.withValues(alpha: 0.35),
                                ),
                              ),
                              child: Center(
                                child:
                                    visible
                                        ? _mines[index]
                                            ? const Icon(
                                              Icons.close_rounded,
                                              color: Colors.redAccent,
                                              size: 17,
                                            )
                                            : Text(
                                              _numbers[index] == 0
                                                  ? ''
                                                  : '${_numbers[index]}',
                                              style: TextStyle(
                                                color: _numberColor(
                                                  _numbers[index],
                                                ),
                                                fontWeight: FontWeight.w900,
                                                fontSize: 16,
                                              ),
                                            )
                                        : _flagged.contains(index)
                                        ? Icon(
                                          Icons.flag_rounded,
                                          color: accent,
                                          size: 15,
                                        )
                                        : null,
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
            const SizedBox(height: 12),
            GameAction(
              label: 'New field',
              icon: Icons.refresh_rounded,
              onPressed: _reset,
              accent: accent,
            ),
          ],
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// CONNECT FOUR
// -----------------------------------------------------------------------------

class ConnectFourGame extends StatefulWidget {
  final GameDefinition definition;

  const ConnectFourGame({super.key, required this.definition});

  @override
  State<ConnectFourGame> createState() => _ConnectFourGameState();
}

class _ConnectFourGameState extends State<ConnectFourGame> {
  static const _columns = 7;
  static const _rows = 6;
  final _random = math.Random();
  List<int> _board = List.filled(_columns * _rows, 0);
  bool _vsCpu = true;
  bool _locked = false;
  int _turn = 1;
  int _winner = 0;
  int _wins = 0;
  int _losses = 0;
  Timer? _aiTimer;
  bool _recorded = false;

  @override
  void dispose() {
    _aiTimer?.cancel();
    super.dispose();
  }

  void _reset() {
    _aiTimer?.cancel();
    setState(() {
      _board = List.filled(_columns * _rows, 0);
      _turn = 1;
      _winner = 0;
      _locked = false;
      _recorded = false;
    });
  }

  bool _drop(int column, int player) {
    for (var row = _rows - 1; row >= 0; row--) {
      final index = row * _columns + column;
      if (_board[index] == 0) {
        _board[index] = player;
        return true;
      }
    }
    return false;
  }

  int _winnerFor(List<int> board) {
    for (var row = 0; row < _rows; row++) {
      for (var column = 0; column < _columns; column++) {
        final value = board[row * _columns + column];
        if (value == 0) continue;
        for (final direction in const [
          [0, 1],
          [1, 0],
          [1, 1],
          [1, -1],
        ]) {
          var count = 1;
          for (var step = 1; step < 4; step++) {
            final nextRow = row + direction[0] * step;
            final nextColumn = column + direction[1] * step;
            if (nextRow < 0 ||
                nextRow >= _rows ||
                nextColumn < 0 ||
                nextColumn >= _columns ||
                board[nextRow * _columns + nextColumn] != value) {
              break;
            }
            count++;
          }
          if (count >= 4) return value;
        }
      }
    }
    return board.every((cell) => cell != 0) ? 3 : 0;
  }

  void _play(int column) {
    if (_locked || _winner != 0 || _turn != 1) return;
    if (!_drop(column, 1)) return;
    _afterMove(1);
    if (_winner != 0 || !_vsCpu) return;
    _locked = true;
    _turn = 2;
    _aiTimer = Timer(const Duration(milliseconds: 350), () {
      if (!mounted || _winner != 0) return;
      final move = _cpuColumn();
      _drop(move, 2);
      _afterMove(2);
      _locked = false;
      if (_winner == 0) _turn = 1;
      setState(() {});
    });
    setState(() {});
  }

  void _afterMove(int player) {
    _winner = _winnerFor(_board);
    if (_winner == 1) {
      _wins++;
      _finish();
    } else if (_winner == 2) {
      _losses++;
      _finish();
    } else if (_winner == 3) {
      _finish();
    } else if (!_vsCpu) {
      _turn = player == 1 ? 2 : 1;
    }
  }

  int _cpuColumn() {
    final open = [
      for (var column = 0; column < _columns; column++)
        if (_board[column] == 0) column,
    ];
    if (open.isEmpty) return 0;
    for (final candidate in open) {
      final copy = [..._board];
      if (_dropOn(copy, candidate, 2) && _winnerFor(copy) == 2) {
        return candidate;
      }
    }
    for (final candidate in open) {
      final copy = [..._board];
      if (_dropOn(copy, candidate, 1) && _winnerFor(copy) == 1) {
        return candidate;
      }
    }
    if (open.contains(3)) return 3;
    return open[_random.nextInt(open.length)];
  }

  bool _dropOn(List<int> board, int column, int player) {
    for (var row = _rows - 1; row >= 0; row--) {
      final index = row * _columns + column;
      if (board[index] == 0) {
        board[index] = player;
        return true;
      }
    }
    return false;
  }

  void _finish() {
    if (_recorded) return;
    _recorded = true;
    unawaited(gameStats.recordPlay(widget.definition.storageKey));
    unawaited(gameStats.saveBest(widget.definition.storageKey, _wins));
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
                GameStat(label: 'Wins', value: '$_wins', accent: accent),
                GameStat(
                  label: 'Losses',
                  value: '$_losses',
                  accent: Colors.redAccent,
                ),
                GameStat(
                  label: 'Turn',
                  value:
                      _winner == 0
                          ? _turn == 1
                              ? 'YOU'
                              : 'CPU'
                          : 'DONE',
                  accent: const Color(0xFFFFCC00),
                ),
              ],
            ),
            const SizedBox(height: 12),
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
              ],
            ),
            const SizedBox(height: 12),
            Expanded(
              child: Center(
                child: AspectRatio(
                  aspectRatio: _columns / _rows,
                  child: GamePanel(
                    padding: const EdgeInsets.all(8),
                    radius: 21,
                    child: GridView.builder(
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: _columns,
                            mainAxisSpacing: 5,
                            crossAxisSpacing: 5,
                          ),
                      itemCount: _board.length,
                      itemBuilder: (context, index) {
                        final value = _board[index];
                        return Semantics(
                          button: true,
                          label:
                              'Column ${index % _columns + 1}, ${value == 0
                                  ? 'empty'
                                  : value == 1
                                  ? 'your disc'
                                  : 'CPU disc'}',
                          onTap: () => _play(index % _columns),
                          child: InkWell(
                            onTap: () => _play(index % _columns),
                            borderRadius: BorderRadius.circular(30),
                            child: Container(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color:
                                    value == 1
                                        ? accent
                                        : value == 2
                                        ? Colors.amber
                                        : Colors.black.withValues(alpha: 0.3),
                                border: Border.all(
                                  color:
                                      value == 0
                                          ? Colors.white12
                                          : Colors.white70,
                                  width: value == 0 ? 1 : 1.5,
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
            ),
            const SizedBox(height: 12),
            Text(
              _winner == 0
                  ? 'Tap any cell in a column to drop a disc.'
                  : _winner == 3
                  ? 'Board full — draw game.'
                  : _winner == 1
                  ? 'You connected four!'
                  : 'CPU connected four.',
              style: GlassTextStyles.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// SIMON PULSE
// -----------------------------------------------------------------------------

class SimonPulseGame extends StatefulWidget {
  final GameDefinition definition;

  const SimonPulseGame({super.key, required this.definition});

  @override
  State<SimonPulseGame> createState() => _SimonPulseGameState();
}

class _SimonPulseGameState extends State<SimonPulseGame>
    with GameLifecycleState<SimonPulseGame> {
  final _random = math.Random();
  final _sequence = <int>[];
  int _input = 0;
  int _active = -1;
  int _round = 0;
  bool _showing = false;
  bool _started = false;
  bool _failed = false;
  int _token = 0;
  bool _recorded = false;

  @override
  void onGamePaused() {
    _token++;
    if (_started && !_failed) {
      setState(() {
        _showing = true;
        _active = -1;
      });
    }
  }

  @override
  void onGameResumed() {
    if (_started && !_failed) {
      _input = 0;
      _playSequence(++_token);
    }
  }

  @override
  void dispose() {
    _token++;
    super.dispose();
  }

  void _start() {
    _token++;
    _sequence.clear();
    _input = 0;
    _round = 0;
    _started = true;
    _failed = false;
    _recorded = false;
    _addStep();
  }

  void _addStep() {
    _sequence.add(_random.nextInt(4));
    _round = _sequence.length;
    _input = 0;
    _playSequence(_token);
  }

  Future<void> _playSequence(int token) async {
    _showing = true;
    if (mounted) setState(() {});
    await Future.delayed(const Duration(milliseconds: 350));
    for (final item in List<int>.of(_sequence)) {
      if (!mounted || token != _token) return;
      setState(() => _active = item);
      await Future.delayed(const Duration(milliseconds: 520));
      if (!mounted || token != _token) return;
      setState(() => _active = -1);
      await Future.delayed(const Duration(milliseconds: 120));
    }
    if (!mounted || token != _token) return;
    setState(() => _showing = false);
  }

  void _tap(int index) {
    if (!_started || _showing || _failed || _input >= _sequence.length) return;
    if (_sequence[_input] != index) {
      _failed = true;
      if (!_recorded) {
        _recorded = true;
        unawaited(gameStats.recordPlay(widget.definition.storageKey));
        unawaited(gameStats.saveBest(widget.definition.storageKey, _round - 1));
      }
      setState(() {});
      return;
    }
    _input++;
    if (_input == _sequence.length) {
      _showing = true;
      final token = _token;
      Future.delayed(const Duration(milliseconds: 400), () {
        if (mounted && token == _token && _started && !_failed) {
          _token++;
          _addStep();
        }
      });
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final accent = widget.definition.accent;
    final colors = [
      const Color(0xFFFF2E93),
      const Color(0xFF00E5FF),
      const Color(0xFFFFCC00),
      const Color(0xFF00FF88),
    ];
    final icons = [
      Icons.circle_rounded,
      Icons.square_rounded,
      Icons.change_history_rounded,
      Icons.star_rounded,
    ];
    return GameScaffold(
      definition: widget.definition,
      onReset: _start,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 18),
        child: Column(
          children: [
            GameStatRow(
              children: [
                GameStat(label: 'Round', value: '$_round', accent: accent),
                GameStat(
                  label: 'Best',
                  value: '${gameStats.best(widget.definition.storageKey)}',
                  accent: const Color(0xFFFFCC00),
                ),
                GameStat(
                  label: 'State',
                  value:
                      _failed
                          ? 'MISS'
                          : _showing
                          ? 'WATCH'
                          : _started
                          ? 'PLAY'
                          : 'READY',
                  accent: _failed ? Colors.redAccent : const Color(0xFF00FF88),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Expanded(
              child: Center(
                child: AspectRatio(
                  aspectRatio: 1,
                  child: GridView.builder(
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          mainAxisSpacing: 14,
                          crossAxisSpacing: 14,
                        ),
                    itemCount: 4,
                    itemBuilder: (context, index) {
                      final active = _active == index;
                      return Semantics(
                        button: true,
                        label: 'Pulse ${index + 1}',
                        onTap: () => _tap(index),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(30),
                          onTap: () => _tap(index),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            decoration: BoxDecoration(
                              color:
                                  active
                                      ? colors[index]
                                      : colors[index].withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(30),
                              border: Border.all(
                                color:
                                    active
                                        ? Colors.white
                                        : colors[index].withValues(alpha: 0.55),
                                width: active ? 3 : 1.2,
                              ),
                              boxShadow:
                                  active
                                      ? [
                                        BoxShadow(
                                          color: colors[index].withValues(
                                            alpha: 0.65,
                                          ),
                                          blurRadius: 28,
                                        ),
                                      ]
                                      : null,
                            ),
                            child: Icon(
                              icons[index],
                              color: active ? Colors.black : colors[index],
                              size: 40,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              _failed
                  ? 'Pattern broken at round $_round.'
                  : !_started
                  ? 'Start a sequence, then repeat every pulse.'
                  : _showing
                  ? 'Watch the pulse…'
                  : 'Your turn  ·  ${_sequence.length - _input} left',
              style: GlassTextStyles.bodyMedium.copyWith(
                color: _failed ? Colors.redAccent : Colors.white70,
              ),
            ),
            const SizedBox(height: 12),
            GameAction(
              label:
                  _started && !_failed ? 'Restart sequence' : 'Start sequence',
              icon:
                  _started && !_failed
                      ? Icons.refresh_rounded
                      : Icons.play_arrow_rounded,
              onPressed: _start,
              accent: accent,
            ),
          ],
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// COLOR RUSH
// -----------------------------------------------------------------------------

class ColorRushGame extends StatefulWidget {
  final GameDefinition definition;

  const ColorRushGame({super.key, required this.definition});

  @override
  State<ColorRushGame> createState() => _ColorRushGameState();
}

class _ColorRushGameState extends State<ColorRushGame>
    with GameLifecycleState<ColorRushGame> {
  static const _names = ['CYAN', 'PINK', 'GOLD', 'LIME', 'PURPLE', 'ORANGE'];
  static const _colors = [
    Color(0xFF00E5FF),
    Color(0xFFFF2E93),
    Color(0xFFFFCC00),
    Color(0xFF80FF00),
    Color(0xFF8A2BE2),
    Color(0xFFFFA500),
  ];
  final _random = math.Random();
  Timer? _timer;
  int _ink = 0;
  int _word = 1;
  int _score = 0;
  int _combo = 0;
  int _seconds = 30;
  bool _running = false;
  bool _recorded = false;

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
    if (_running && _timer == null) {
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted || !_running) return;
        setState(() => _seconds--);
        if (_seconds <= 0) _finish();
      });
    }
  }

  void _reset({bool start = true}) {
    _timer?.cancel();
    _score = 0;
    _combo = 0;
    _seconds = 30;
    _running = start;
    _recorded = false;
    _next();
    if (start) {
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted || !_running) return;
        setState(() => _seconds--);
        if (_seconds <= 0) _finish();
      });
    }
    if (mounted) setState(() {});
  }

  void _next() {
    _ink = _random.nextInt(_colors.length);
    do {
      _word = _random.nextInt(_names.length);
    } while (_word == _ink);
  }

  void _choose(int colorIndex) {
    if (!_running) return;
    setState(() {
      if (colorIndex == _ink) {
        _combo++;
        _score += 1 + (_combo ~/ 4);
      } else {
        _combo = 0;
        _score = math.max(0, _score - 1);
      }
      _next();
    });
  }

  void _finish() {
    if (!_running) return;
    _running = false;
    _timer?.cancel();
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
      onReset: () => _reset(),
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
            const SizedBox(height: 24),
            Text(
              'THE INK COLOR IS',
              style: GlassTextStyles.labelSmall.copyWith(color: accent),
            ),
            const SizedBox(height: 12),
            GamePanel(
              color:
                  _running
                      ? _colors[_ink].withValues(alpha: 0.1)
                      : Colors.white.withValues(alpha: 0.05),
              child: Center(
                child: Text(
                  _names[_word],
                  style: TextStyle(
                    color: _colors[_ink],
                    fontSize: 42,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 2,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              _running
                  ? 'Ignore the word. Tap the matching color.'
                  : _seconds == 0
                  ? 'RUN COMPLETE'
                  : 'Start a color sprint.',
              style: GlassTextStyles.bodyMedium.copyWith(
                color: _running ? Colors.white70 : accent,
              ),
            ),
            const SizedBox(height: 22),
            Expanded(
              child: GridView.builder(
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                ),
                itemCount: _names.length,
                itemBuilder:
                    (context, index) => Semantics(
                      button: true,
                      label: _names[index],
                      onTap: () => _choose(index),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(18),
                        onTap: () => _choose(index),
                        child: GamePanel(
                          padding: const EdgeInsets.all(10),
                          radius: 18,
                          color: _colors[index].withValues(alpha: 0.14),
                          child: Center(
                            child: Text(
                              _names[index],
                              style: TextStyle(
                                color: _colors[index],
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.8,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
              ),
            ),
            const SizedBox(height: 12),
            GameAction(
              label: _running ? 'End run' : 'Start run',
              icon: _running ? Icons.stop_rounded : Icons.play_arrow_rounded,
              onPressed: _running ? _finish : () => _reset(),
              accent: accent,
            ),
          ],
        ),
      ),
    );
  }
}
