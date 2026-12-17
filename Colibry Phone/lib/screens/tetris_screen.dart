import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import '../services/theme_colors.dart';

class TetrisScreen extends StatelessWidget {
  const TetrisScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Scaffold(
      backgroundColor: colors.scaffold,
      appBar: AppBar(
        title: Text('Tetris', style: TextStyle(color: colors.textPrimary)),
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: IconThemeData(color: colors.textPrimary),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SafeArea(child: TetrisGame(boardColor: colors.surface)),
    );
  }
}

class TetrisGame extends StatefulWidget {
  final Color boardColor;
  const TetrisGame({super.key, required this.boardColor});

  @override
  State<TetrisGame> createState() => _TetrisGameState();
}

class _TetrisGameState extends State<TetrisGame> {
  static const int boardWidth = 10;
  static const int boardHeight = 20;
  late List<List<int?>> board;
  Piece? currentPiece;
  Piece? nextPiece;
  Piece? holdPiece;
  bool canHold = true;
  int score = 0;
  int level = 1;
  int linesCleared = 0;
  bool gameOver = false;
  bool paused = false;

  Timer? dropTimer;
  int dropInterval = 1000;

  List<int> bag = [];
  final Random random = Random();

  List<Color> _pieceColors(AppSemanticColors colors) => [
    colors.accent,
    colors.success,
    colors.favorite,
    Color.lerp(colors.accent, colors.favorite, 0.35)!,
    colors.success.withAlpha(230),
    colors.textPrimary.withAlpha(210),
    colors.destructive,
  ];

  @override
  void initState() {
    super.initState();
    _initGame();
  }

  @override
  void dispose() {
    dropTimer?.cancel();
    super.dispose();
  }

  void _initGame() {
    board = List.generate(boardHeight, (_) => List.filled(boardWidth, null));
    score = 0;
    level = 1;
    linesCleared = 0;
    gameOver = false;
    paused = false;
    holdPiece = null;
    canHold = true;
    bag = [];
    _refillBag();
    nextPiece = _getNextPiece();
    _spawnPiece();
    _startTimer();
  }

  void _refillBag() {
    bag = List.generate(7, (i) => i)..shuffle(random);
  }

  Piece _getNextPiece() {
    if (bag.isEmpty) _refillBag();
    return Piece(type: bag.removeAt(0));
  }

  void _spawnPiece() {
    currentPiece = nextPiece;
    nextPiece = _getNextPiece();
    canHold = true;

    if (currentPiece == null ||
        !_isValidPosition(currentPiece!, currentPiece!.x, currentPiece!.y)) {
      setState(() => gameOver = true);
      dropTimer?.cancel();
    }
  }

  bool _isValidPosition(Piece piece, int x, int y) {
    for (int py = 0; py < piece.shape.length; py++) {
      for (int px = 0; px < piece.shape[py].length; px++) {
        if (piece.shape[py][px] == 1) {
          int boardX = x + px;
          int boardY = y + py;
          if (boardX < 0 || boardX >= boardWidth || boardY >= boardHeight)
            return false;
          if (boardY >= 0 && board[boardY][boardX] != null) return false;
        }
      }
    }
    return true;
  }

  void _lockPiece() {
    if (currentPiece == null) return;
    for (int py = 0; py < currentPiece!.shape.length; py++) {
      for (int px = 0; px < currentPiece!.shape[py].length; px++) {
        if (currentPiece!.shape[py][px] == 1) {
          int boardX = currentPiece!.x + px;
          int boardY = currentPiece!.y + py;
          if (boardY >= 0) {
            board[boardY][boardX] = currentPiece!.type;
          }
        }
      }
    }
    _clearLines();
    _spawnPiece();
  }

  void _clearLines() {
    int lines = 0;
    for (int y = boardHeight - 1; y >= 0; y--) {
      if (board[y].every((cell) => cell != null)) {
        board.removeAt(y);
        board.insert(0, List.filled(boardWidth, null));
        lines++;
        y++;
      }
    }

    if (lines > 0) {
      linesCleared += lines;
      score += _getLineScore(lines) * level;
      level = (linesCleared ~/ 10) + 1;
      dropInterval = (1000 - (level - 1) * 80).clamp(100, 1000);
      dropTimer?.cancel();
      _startTimer();
    }
  }

  int _getLineScore(int lines) {
    switch (lines) {
      case 1:
        return 100;
      case 2:
        return 300;
      case 3:
        return 500;
      case 4:
        return 800;
      default:
        return 0;
    }
  }

  void _startTimer() {
    dropTimer?.cancel();
    dropTimer = Timer.periodic(Duration(milliseconds: dropInterval), (_) {
      if (!paused && !gameOver && mounted) {
        _moveDown();
      }
    });
  }

  void _moveDown() {
    if (currentPiece == null) return;
    if (_isValidPosition(currentPiece!, currentPiece!.x, currentPiece!.y + 1)) {
      setState(() => currentPiece!.y++);
    } else {
      _lockPiece();
      if (mounted) setState(() {});
    }
  }

  void _moveLeft() {
    if (currentPiece == null || paused || gameOver) return;
    if (_isValidPosition(currentPiece!, currentPiece!.x - 1, currentPiece!.y)) {
      setState(() => currentPiece!.x--);
    }
  }

  void _moveRight() {
    if (currentPiece == null || paused || gameOver) return;
    if (_isValidPosition(currentPiece!, currentPiece!.x + 1, currentPiece!.y)) {
      setState(() => currentPiece!.x++);
    }
  }

  void _rotate() {
    if (currentPiece == null || paused || gameOver) return;
    int newRotation = (currentPiece!.rotation + 1) % 4;
    Piece testPiece = Piece(
      type: currentPiece!.type,
      x: currentPiece!.x,
      y: currentPiece!.y,
      rotation: newRotation,
    );

    if (_isValidPosition(testPiece, testPiece.x, testPiece.y)) {
      setState(() => currentPiece!.rotation = newRotation);
      return;
    }
    for (int dx in [-1, 1, -2, 2]) {
      if (_isValidPosition(testPiece, testPiece.x + dx, testPiece.y)) {
        setState(() {
          currentPiece!.rotation = newRotation;
          currentPiece!.x += dx;
        });
        return;
      }
    }
  }

  void _hardDrop() {
    if (currentPiece == null || paused || gameOver) return;
    int dropDistance = 0;
    while (_isValidPosition(
      currentPiece!,
      currentPiece!.x,
      currentPiece!.y + 1,
    )) {
      currentPiece!.y++;
      dropDistance++;
    }
    score += dropDistance * 2;
    setState(() {});
    _lockPiece();
    if (mounted) setState(() {});
  }

  void _hold() {
    if (!canHold || currentPiece == null || paused || gameOver) return;
    setState(() {
      if (holdPiece == null) {
        holdPiece = Piece(type: currentPiece!.type);
        currentPiece = nextPiece;
        nextPiece = _getNextPiece();
      } else {
        Piece temp = Piece(type: holdPiece!.type);
        holdPiece = Piece(type: currentPiece!.type);
        currentPiece = temp;
      }
      canHold = false;
    });
  }

  void _togglePause() {
    if (gameOver) return;
    setState(() => paused = !paused);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (gameOver) {
      return _buildGameOver(colors);
    }

    return Column(
      children: [
        _buildStatsBar(colors),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                _buildHoldPanel(colors),
                const SizedBox(width: 8),
                Expanded(
                  child: AspectRatio(
                    aspectRatio: boardWidth / boardHeight,
                    child: _buildGameBoard(colors, isDark),
                  ),
                ),
                const SizedBox(width: 8),
                _buildNextPanel(colors),
              ],
            ),
          ),
        ),
        if (paused)
          Container(
            padding: const EdgeInsets.all(16),
            child: Text(
              'PAUSED',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: colors.accent,
              ),
            ),
          ),
        _buildControls(colors),
        const SizedBox(height: 8),
      ],
    );
  }

  Widget _buildStatsBar(AppSemanticColors colors) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _statItem('Score', '$score', colors),
          _statItem('Level', '$level', colors),
          _statItem('Lines', '$linesCleared', colors),
        ],
      ),
    );
  }

  Widget _statItem(String label, String value, AppSemanticColors colors) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colors.divider),
      ),
      child: Column(
        children: [
          Text(label, style: TextStyle(fontSize: 11, color: colors.textHint)),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: colors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHoldPanel(AppSemanticColors colors) {
    return Column(
      children: [
        Text(
          'HOLD',
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.bold,
            color: colors.textHint,
          ),
        ),
        const SizedBox(height: 4),
        Container(
          width: 60,
          height: 60,
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: colors.divider),
          ),
          child:
              holdPiece != null
                  ? CustomPaint(
                    painter: MiniPiecePainter(holdPiece!, _pieceColors(colors)),
                  )
                  : Center(
                    child: Icon(Icons.block, color: colors.textHint, size: 20),
                  ),
        ),
      ],
    );
  }

  Widget _buildNextPanel(AppSemanticColors colors) {
    return Column(
      children: [
        Text(
          'NEXT',
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.bold,
            color: colors.textHint,
          ),
        ),
        const SizedBox(height: 4),
        Container(
          width: 60,
          height: 60,
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: colors.divider),
          ),
          child:
              nextPiece != null
                  ? CustomPaint(
                    painter: MiniPiecePainter(nextPiece!, _pieceColors(colors)),
                  )
                  : const SizedBox.shrink(),
        ),
      ],
    );
  }

  Widget _buildGameBoard(AppSemanticColors colors, bool isDark) {
    return GestureDetector(
      onTap: _rotate,
      onVerticalDragEnd: (details) {
        if (details.primaryVelocity != null) {
          if (details.primaryVelocity! > 200) {
            _hardDrop();
          } else if (details.primaryVelocity! < -200) {
            _moveDown();
          }
        }
      },
      onHorizontalDragEnd: (details) {
        if (details.primaryVelocity != null) {
          if (details.primaryVelocity! > 100) {
            _moveRight();
          } else if (details.primaryVelocity! < -100) {
            _moveLeft();
          }
        }
      },
      child: Container(
        decoration: BoxDecoration(
          border: Border.all(color: colors.divider, width: 2),
          borderRadius: BorderRadius.circular(8),
          color: widget.boardColor,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: CustomPaint(
            painter: TetrisPainter(
              board: board,
              currentPiece: currentPiece,
              pieceColors: _pieceColors(colors),
              gridColor: colors.divider.withAlpha(40),
            ),
            size: Size.infinite,
          ),
        ),
      ),
    );
  }

  Widget _buildControls(AppSemanticColors colors) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _controlBtn(Icons.rotate_left, colors.accent, _rotate),
              const SizedBox(width: 12),
              _controlBtn(Icons.arrow_left, colors.textPrimary, _moveLeft),
              const SizedBox(width: 12),
              _controlBtn(Icons.arrow_drop_down, colors.textPrimary, _moveDown),
              const SizedBox(width: 12),
              _controlBtn(Icons.arrow_right, colors.textPrimary, _moveRight),
              const SizedBox(width: 12),
              _controlBtn(Icons.rotate_right, colors.accent, _rotate),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _controlBtn(Icons.save, colors.favorite, _hold),
              const SizedBox(width: 16),
              _controlBtn(
                Icons.keyboard_double_arrow_down,
                colors.destructive,
                _hardDrop,
              ),
              const SizedBox(width: 16),
              _controlBtn(
                paused ? Icons.play_arrow : Icons.pause,
                colors.success,
                _togglePause,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _controlBtn(IconData icon, Color color, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: color.withAlpha(20),
          shape: BoxShape.circle,
          border: Border.all(color: color.withAlpha(60)),
        ),
        child: Icon(icon, color: color, size: 24),
      ),
    );
  }

  Widget _buildGameOver(AppSemanticColors colors) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.gamepad, size: 64, color: colors.destructive),
          const SizedBox(height: 16),
          Text(
            'Game Over',
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.bold,
              color: colors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Score: $score',
            style: TextStyle(fontSize: 20, color: colors.textSecondary),
          ),
          Text(
            'Level: $level  |  Lines: $linesCleared',
            style: TextStyle(fontSize: 14, color: colors.textHint),
          ),
          const SizedBox(height: 32),
          ElevatedButton.icon(
            onPressed: _initGame,
            icon: const Icon(Icons.replay),
            label: const Text('Play Again'),
          ),
          const SizedBox(height: 16),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'Back to Games',
              style: TextStyle(color: colors.textSecondary),
            ),
          ),
        ],
      ),
    );
  }
}

class Piece {
  final int type;
  int x;
  int y;
  int rotation;

  Piece({required this.type, this.x = 3, this.y = 0, this.rotation = 0});

  List<List<int>> get shape => shapes[type][rotation];

  static final List<List<List<List<int>>>> shapes = [
    // I
    [
      [
        [0, 0, 0, 0],
        [1, 1, 1, 1],
        [0, 0, 0, 0],
        [0, 0, 0, 0],
      ],
      [
        [0, 0, 1, 0],
        [0, 0, 1, 0],
        [0, 0, 1, 0],
        [0, 0, 1, 0],
      ],
      [
        [0, 0, 0, 0],
        [0, 0, 0, 0],
        [1, 1, 1, 1],
        [0, 0, 0, 0],
      ],
      [
        [0, 1, 0, 0],
        [0, 1, 0, 0],
        [0, 1, 0, 0],
        [0, 1, 0, 0],
      ],
    ],
    // J
    [
      [
        [1, 0, 0],
        [1, 1, 1],
        [0, 0, 0],
      ],
      [
        [0, 1, 1],
        [0, 1, 0],
        [0, 1, 0],
      ],
      [
        [0, 0, 0],
        [1, 1, 1],
        [0, 0, 1],
      ],
      [
        [0, 1, 0],
        [0, 1, 0],
        [1, 1, 0],
      ],
    ],
    // L
    [
      [
        [0, 0, 1],
        [1, 1, 1],
        [0, 0, 0],
      ],
      [
        [0, 1, 0],
        [0, 1, 0],
        [0, 1, 1],
      ],
      [
        [0, 0, 0],
        [1, 1, 1],
        [1, 0, 0],
      ],
      [
        [1, 1, 0],
        [0, 1, 0],
        [0, 1, 0],
      ],
    ],
    // O
    [
      [
        [1, 1],
        [1, 1],
      ],
      [
        [1, 1],
        [1, 1],
      ],
      [
        [1, 1],
        [1, 1],
      ],
      [
        [1, 1],
        [1, 1],
      ],
    ],
    // S
    [
      [
        [0, 1, 1],
        [1, 1, 0],
        [0, 0, 0],
      ],
      [
        [0, 1, 0],
        [0, 1, 1],
        [0, 0, 1],
      ],
      [
        [0, 0, 0],
        [0, 1, 1],
        [1, 1, 0],
      ],
      [
        [1, 0, 0],
        [1, 1, 0],
        [0, 1, 0],
      ],
    ],
    // T
    [
      [
        [0, 1, 0],
        [1, 1, 1],
        [0, 0, 0],
      ],
      [
        [0, 1, 0],
        [0, 1, 1],
        [0, 1, 0],
      ],
      [
        [0, 0, 0],
        [1, 1, 1],
        [0, 1, 0],
      ],
      [
        [0, 1, 0],
        [1, 1, 0],
        [0, 1, 0],
      ],
    ],
    // Z
    [
      [
        [1, 1, 0],
        [0, 1, 1],
        [0, 0, 0],
      ],
      [
        [0, 0, 1],
        [0, 1, 1],
        [0, 1, 0],
      ],
      [
        [0, 0, 0],
        [1, 1, 0],
        [0, 1, 1],
      ],
      [
        [0, 1, 0],
        [1, 1, 0],
        [1, 0, 0],
      ],
    ],
  ];
}

class TetrisPainter extends CustomPainter {
  final List<List<int?>> board;
  final Piece? currentPiece;
  final List<Color> pieceColors;
  final Color gridColor;

  TetrisPainter({
    required this.board,
    required this.currentPiece,
    required this.pieceColors,
    required this.gridColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final double cellW = size.width / board[0].length;
    final double cellH = size.height / board.length;

    // Draw board cells
    for (int y = 0; y < board.length; y++) {
      for (int x = 0; x < board[y].length; x++) {
        final rect = Rect.fromLTWH(x * cellW, y * cellH, cellW, cellH);
        if (board[y][x] != null) {
          _drawCell(canvas, rect, pieceColors[board[y][x]!], false);
        } else {
          canvas.drawRect(rect.deflate(0.5), Paint()..color = gridColor);
        }
      }
    }

    // Draw ghost piece
    if (currentPiece != null) {
      int ghostY = currentPiece!.y;
      while (true) {
        Piece ghost = Piece(
          type: currentPiece!.type,
          x: currentPiece!.x,
          y: ghostY + 1,
          rotation: currentPiece!.rotation,
        );
        bool valid = true;
        for (int py = 0; py < ghost.shape.length; py++) {
          for (int px = 0; px < ghost.shape[py].length; px++) {
            if (ghost.shape[py][px] == 1) {
              int boardX = ghost.x + px;
              int boardY = ghost.y + py;
              if (boardX < 0 ||
                  boardX >= board[0].length ||
                  boardY >= board.length) {
                valid = false;
                break;
              }
              if (boardY >= 0 && board[boardY][boardX] != null) {
                valid = false;
                break;
              }
            }
          }
          if (!valid) break;
        }
        if (!valid) break;
        ghostY++;
      }

      for (int py = 0; py < currentPiece!.shape.length; py++) {
        for (int px = 0; px < currentPiece!.shape[py].length; px++) {
          if (currentPiece!.shape[py][px] == 1) {
            final rect = Rect.fromLTWH(
              (currentPiece!.x + px) * cellW,
              (ghostY + py) * cellH,
              cellW,
              cellH,
            );
            canvas.drawRect(
              rect.deflate(2),
              Paint()
                ..color = pieceColors[currentPiece!.type].withAlpha(40)
                ..style = PaintingStyle.stroke
                ..strokeWidth = 2,
            );
          }
        }
      }
    }

    // Draw current piece
    if (currentPiece != null) {
      for (int py = 0; py < currentPiece!.shape.length; py++) {
        for (int px = 0; px < currentPiece!.shape[py].length; px++) {
          if (currentPiece!.shape[py][px] == 1) {
            final rect = Rect.fromLTWH(
              (currentPiece!.x + px) * cellW,
              (currentPiece!.y + py) * cellH,
              cellW,
              cellH,
            );
            _drawCell(canvas, rect, pieceColors[currentPiece!.type], true);
          }
        }
      }
    }
  }

  void _drawCell(Canvas canvas, Rect rect, Color color, bool isCurrent) {
    final paint = Paint()..color = color;
    canvas.drawRect(rect.deflate(1), paint);

    // Highlight
    final highlightPaint =
        Paint()
          ..color = Colors.white.withAlpha(isCurrent ? 80 : 50)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1;
    canvas.drawRect(rect.deflate(2), highlightPaint);

    // Shadow
    final shadowPaint =
        Paint()
          ..color = Colors.black.withAlpha(isCurrent ? 60 : 40)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1;
    final shadowRect = Rect.fromLTRB(
      rect.left + 1,
      rect.top + 1,
      rect.right - 1,
      rect.bottom - 1,
    );
    canvas.drawRect(shadowRect, shadowPaint);
  }

  @override
  bool shouldRepaint(covariant TetrisPainter old) => true;
}

class MiniPiecePainter extends CustomPainter {
  final Piece piece;
  final List<Color> pieceColors;

  MiniPiecePainter(this.piece, this.pieceColors);

  @override
  void paint(Canvas canvas, Size size) {
    final shape = piece.shape;
    int rows = shape.length;
    int cols = shape[0].length;
    double cellW = size.width / (cols + 2);
    double cellH = size.height / (rows + 2);
    double cellSize = cellW < cellH ? cellW : cellH;
    double offsetX = (size.width - cols * cellSize) / 2;
    double offsetY = (size.height - rows * cellSize) / 2;

    for (int y = 0; y < rows; y++) {
      for (int x = 0; x < cols; x++) {
        if (shape[y][x] == 1) {
          final rect = Rect.fromLTWH(
            offsetX + x * cellSize,
            offsetY + y * cellSize,
            cellSize - 1,
            cellSize - 1,
          );
          final paint = Paint()..color = pieceColors[piece.type];
          canvas.drawRect(rect, paint);

          final highlight =
              Paint()
                ..color = Colors.white.withAlpha(60)
                ..style = PaintingStyle.stroke
                ..strokeWidth = 1;
          canvas.drawRect(rect.deflate(1), highlight);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => true;
}
