import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/theme_colors.dart';

class FlappyBirdScreen extends StatefulWidget {
  const FlappyBirdScreen({super.key});

  @override
  State<FlappyBirdScreen> createState() => _FlappyBirdScreenState();
}

class _FlappyBirdScreenState extends State<FlappyBirdScreen>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final math.Random _random = math.Random();

  // Screen constraints
  static const double _gameWidth = 360.0;
  static const double _gameHeight = 600.0;
  static const double _groundHeight = 80.0;

  // Game state
  bool _isPlaying = false;
  bool _isGameOver = false;
  bool _isPaused = false;
  int _score = 0;
  int _highScore = 0;

  // Physics constants - slower, more forgiving
  static const double _gravity = 550.0; // logical px/s^2
  static const double _jumpForce = -250.0; // logical px/s
  static const double _pipeSpeed = 95.0; // logical px/s
  static const double _pipeSpacing = 320.0; // distance between pipes
  static const double _pipeGap = 150.0; // gap height - wider
  static const double _minPipeHeight = 70.0;

  // Player properties
  double _playerY = _gameHeight / 2;
  double _playerVelocity = 0.0;
  double _playerAngle = 0.0;
  final double _playerRadius = 15.0;

  // Game lists
  final List<_Pipe> _pipes = [];
  final List<_Cloud> _clouds = [];
  final List<_SmokeParticle> _particles = [];

  @override
  void initState() {
    super.initState();
    _loadHighScore();

    // Spawn some initial clouds
    for (int i = 0; i < 5; i++) {
      _clouds.add(
        _Cloud(
          x: _random.nextDouble() * _gameWidth,
          y: _random.nextDouble() * 150 + 40,
          speed: _random.nextDouble() * 20 + 10,
          size: _random.nextDouble() * 30 + 20,
        ),
      );
    }

    _ticker = createTicker(_tick);
    _ticker.start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  Future<void> _loadHighScore() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _highScore = prefs.getInt('flappy_jet_high_score') ?? 0;
    });
  }

  Future<void> _saveHighScore() async {
    if (_score > _highScore) {
      _highScore = _score;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('flappy_jet_high_score', _highScore);
    }
  }

  void _startGame() {
    setState(() {
      _isPlaying = true;
      _isGameOver = false;
      _isPaused = false;
      _score = 0;
      _playerY = _gameHeight / 2.2;
      _playerVelocity = 0.0;
      _playerAngle = 0.0;
      _pipes.clear();
      _particles.clear();

      // Spawn first pipe
      _spawnPipe(_gameWidth + 100);
    });
  }

  void _flap() {
    if (!_isPlaying) {
      _startGame();
      return;
    }
    if (_isPaused || _isGameOver) return;

    setState(() {
      _playerVelocity = _jumpForce;

      // Spawn jet fire particles
      for (int i = 0; i < 5; i++) {
        _particles.add(
          _SmokeParticle(
            x: 75.0, // approx player X
            y: _playerY + 5,
            vx: -_random.nextDouble() * 100 - 50,
            vy: _random.nextDouble() * 60 - 30,
            color: Colors.orangeAccent,
            life: _random.nextDouble() * 0.4 + 0.2,
            size: _random.nextDouble() * 6.0 + 3.0,
          ),
        );
      }
    });
  }

  void _spawnPipe(double startX) {
    final double maxH = _gameHeight - _groundHeight - _pipeGap - _minPipeHeight;
    final double topHeight =
        _random.nextDouble() * (maxH - _minPipeHeight) + _minPipeHeight;
    _pipes.add(
      _Pipe(
        x: startX,
        topHeight: topHeight,
        bottomHeight: _gameHeight - _groundHeight - topHeight - _pipeGap,
      ),
    );
  }

  void _togglePause() {
    setState(() {
      _isPaused = !_isPaused;
    });
  }

  void _tick(Duration duration) {
    if (!mounted) return;
    final double dt = 0.0166; // Fixed timestep approx 60fps

    setState(() {
      // Update background elements
      _updateBackground(dt);

      if (_isPlaying && !_isPaused && !_isGameOver) {
        _updateGame(dt);
      }
    });
  }

  void _updateBackground(double dt) {
    // Clouds parallax
    for (final cloud in _clouds) {
      cloud.x -= cloud.speed * dt;
      if (cloud.x < -cloud.size * 1.5) {
        cloud.x = _gameWidth + 50;
        cloud.y = _random.nextDouble() * 150 + 40;
      }
    }

    // Update exhaust / hit particles
    for (int i = _particles.length - 1; i >= 0; i--) {
      final p = _particles[i];
      p.life -= dt;
      p.x += p.vx * dt;
      p.y += p.vy * dt;
      // Scroll particles left with the environment
      p.x -= _pipeSpeed * dt;
      if (p.life <= 0) {
        _particles.removeAt(i);
      }
    }
  }

  void _updateGame(double dt) {
    // Apply gravity
    _playerVelocity += _gravity * dt;
    _playerY += _playerVelocity * dt;

    // Set angle based on velocity
    _playerAngle = (_playerVelocity * 0.0025).clamp(-0.5, 0.7);

    // Collision: Floor/Ceiling
    if (_playerY - _playerRadius < 0) {
      _playerY = _playerRadius;
      _playerVelocity = 0;
    }
    if (_playerY + _playerRadius > _gameHeight - _groundHeight) {
      _triggerGameOver();
      return;
    }

    // Scroll pipes
    for (int i = _pipes.length - 1; i >= 0; i--) {
      final pipe = _pipes[i];
      pipe.x -= _pipeSpeed * dt;

      // Check scoring
      if (!pipe.passed && pipe.x + 30 < 80) {
        // player X is fixed at 80
        pipe.passed = true;
        _score++;
      }

      // Check collision
      final double pxLeft = pipe.x;
      final double pxRight = pipe.x + 60; // pipe width 60
      final double pYHead = _playerY;
      final double pXHead = 80.0; // player X is fixed at 80

      // A simple bounding box check is enough for rectangular pipes
      final bool hitTop =
          pXHead + _playerRadius > pxLeft &&
          pXHead - _playerRadius < pxRight &&
          pYHead - _playerRadius < pipe.topHeight;

      final bool hitBottom =
          pXHead + _playerRadius > pxLeft &&
          pXHead - _playerRadius < pxRight &&
          pYHead + _playerRadius >
              _gameHeight - _groundHeight - pipe.bottomHeight;

      if (hitTop || hitBottom) {
        _triggerGameOver();
        return;
      }

      // Remove out of bounds pipes
      if (pipe.x < -80) {
        _pipes.removeAt(i);
      }
    }

    // Spawn new pipes
    if (_pipes.isNotEmpty && _pipes.last.x < _gameWidth + 40 - _pipeSpacing) {
      _spawnPipe(_gameWidth + 40);
    }
  }

  void _triggerGameOver() {
    _isGameOver = true;
    _saveHighScore();

    // Spawn crash explosion particles
    for (int i = 0; i < 20; i++) {
      final angle = _random.nextDouble() * math.pi * 2;
      final speed = _random.nextDouble() * 180 + 60;
      _particles.add(
        _SmokeParticle(
          x: 80.0,
          y: _playerY,
          vx: math.cos(angle) * speed,
          vy: math.sin(angle) * speed,
          color: Colors.redAccent,
          life: _random.nextDouble() * 0.6 + 0.3,
          size: _random.nextDouble() * 5.0 + 2.0,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Scaffold(
      backgroundColor: const Color(
        0xFF1E3C72,
      ), // Beautiful blue sky gradient background
      body: SafeArea(
        child: Column(
          children: [
            // Top Bar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(
                      Icons.arrow_back_ios_new,
                      color: Colors.white,
                      size: 20,
                    ),
                    onPressed: () => Navigator.pop(context),
                  ),
                  const Spacer(),
                  Text(
                    'Score: $_score',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      fontFamily: 'monospace',
                    ),
                  ),
                  const SizedBox(width: 20),
                  Text(
                    'Best: $_highScore',
                    style: const TextStyle(
                      color: Colors.amber,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      fontFamily: 'monospace',
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: Icon(
                      _isPaused ? Icons.play_arrow : Icons.pause,
                      color: Colors.white,
                    ),
                    onPressed: _isPlaying && !_isGameOver ? _togglePause : null,
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // Play Field
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: AspectRatio(
                  aspectRatio: _gameWidth / _gameHeight,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: GestureDetector(
                      onTap: _flap,
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Color(0xFF1E3C72), Color(0xFF2A5298)],
                          ),
                          border: Border.all(color: Colors.white12, width: 1.5),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            CustomPaint(
                              painter: _FlappyJetPainter(
                                clouds: _clouds,
                                pipes: _pipes,
                                particles: _particles,
                                playerY: _playerY,
                                playerAngle: _playerAngle,
                                playerRadius: _playerRadius,
                                gameWidth: _gameWidth,
                                gameHeight: _gameHeight,
                                groundHeight: _groundHeight,
                                accentColor: colors.accent,
                              ),
                            ),

                            // Overlay screen details
                            if (!_isPlaying)
                              _buildOverlayPanel(
                                title: 'FLAPPY JET',
                                subtitle:
                                    'Tap anywhere to thrust the jet upward.\nNavigate through neon pipes!',
                                buttonText: 'THRUST OFF',
                                color: Colors.cyanAccent,
                                icon: Icons.flight_takeoff_rounded,
                                onTap: _startGame,
                              ),
                            if (_isGameOver)
                              _buildOverlayPanel(
                                title: 'CRASHED',
                                subtitle: 'Final Altitude: $_score pts',
                                buttonText: 'LAUNCH AGAIN',
                                color: Colors.deepOrangeAccent,
                                icon: Icons.gpp_bad,
                                onTap: _startGame,
                              ),
                            if (_isPaused)
                              _buildOverlayPanel(
                                title: 'SYSTEM PAUSED',
                                subtitle: 'Current Altitude: $_score pts',
                                buttonText: 'RESUME FLIGHT',
                                color: Colors.amberAccent,
                                icon: Icons.play_arrow_rounded,
                                onTap: _togglePause,
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }

  Widget _buildOverlayPanel({
    required String title,
    required String subtitle,
    required String buttonText,
    required Color color,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Container(
      color: Colors.black87,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 54, color: color),
              const SizedBox(height: 16),
              Text(
                title,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 26,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 2,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white60,
                  fontSize: 13,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 30),
              ElevatedButton(
                onPressed: onTap,
                style: ElevatedButton.styleFrom(
                  backgroundColor: color,
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 36,
                    vertical: 14,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  elevation: 8,
                ),
                child: Text(
                  buttonText,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.5,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FlappyJetPainter extends CustomPainter {
  final List<_Cloud> clouds;
  final List<_Pipe> pipes;
  final List<_SmokeParticle> particles;
  final double playerY;
  final double playerAngle;
  final double playerRadius;
  final double gameWidth;
  final double gameHeight;
  final double groundHeight;
  final Color accentColor;

  _FlappyJetPainter({
    required this.clouds,
    required this.pipes,
    required this.particles,
    required this.playerY,
    required this.playerAngle,
    required this.playerRadius,
    required this.gameWidth,
    required this.gameHeight,
    required this.groundHeight,
    required this.accentColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // Map virtual coordinates to physical coordinates
    final double scaleX = size.width / gameWidth;
    final double scaleY = size.height / gameHeight;

    canvas.save();
    canvas.scale(scaleX, scaleY);

    // Clouds
    final cloudPaint = Paint()..color = Colors.white.withAlpha(40);
    for (final c in clouds) {
      canvas.drawCircle(Offset(c.x, c.y), c.size, cloudPaint);
      canvas.drawCircle(
        Offset(c.x - c.size * 0.5, c.y + c.size * 0.2),
        c.size * 0.7,
        cloudPaint,
      );
      canvas.drawCircle(
        Offset(c.x + c.size * 0.5, c.y + c.size * 0.2),
        c.size * 0.7,
        cloudPaint,
      );
    }

    // Particles (Rocket smoke)
    for (final p in particles) {
      final pPaint =
          Paint()
            ..color = p.color.withAlpha(
              (p.life / 0.6 * 255).round().clamp(0, 255),
            );
      canvas.drawCircle(Offset(p.x, p.y), p.size, pPaint);
    }

    // Pipes
    final pipePaint =
        Paint()
          ..color = const Color(0xFF00FFCC) // Neon green/cyan
          ..style = PaintingStyle.fill;
    final pipeBorder =
        Paint()
          ..color = Colors.white60
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5;

    for (final p in pipes) {
      // Top Pipe
      final topRect = Rect.fromLTWH(p.x, 0, 60, p.topHeight);
      canvas.drawRect(topRect, pipePaint);
      canvas.drawRect(topRect, pipeBorder);

      // Top Pipe Lip
      final topLip = Rect.fromLTWH(p.x - 4, p.topHeight - 16, 68, 16);
      canvas.drawRect(topLip, pipePaint);
      canvas.drawRect(topLip, pipeBorder);

      // Bottom Pipe
      final double bPipeY = gameHeight - groundHeight - p.bottomHeight;
      final bottomRect = Rect.fromLTWH(p.x, bPipeY, 60, p.bottomHeight);
      canvas.drawRect(bottomRect, pipePaint);
      canvas.drawRect(bottomRect, pipeBorder);

      // Bottom Pipe Lip
      final bottomLip = Rect.fromLTWH(p.x - 4, bPipeY, 68, 16);
      canvas.drawRect(bottomLip, pipePaint);
      canvas.drawRect(bottomLip, pipeBorder);
    }

    // Ground
    final groundPaint = Paint()..color = const Color(0xFF142036);
    canvas.drawRect(
      Rect.fromLTWH(0, gameHeight - groundHeight, gameWidth, groundHeight),
      groundPaint,
    );

    final groundBorder =
        Paint()
          ..color = const Color(0xFF00FFCC).withAlpha(120)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0;
    canvas.drawLine(
      Offset(0, gameHeight - groundHeight),
      Offset(gameWidth, gameHeight - groundHeight),
      groundBorder,
    );

    // Player Rocket Jet
    canvas.save();
    canvas.translate(80, playerY); // fixed x = 80
    canvas.rotate(playerAngle);

    // Jet fuselage (sleek delta wing pointer)
    final jetPaint = Paint()..color = Colors.yellowAccent;
    final jetPath =
        Path()
          ..moveTo(20, 0)
          ..lineTo(-12, -10)
          ..lineTo(-8, -2)
          ..lineTo(-15, 0)
          ..lineTo(-8, 2)
          ..lineTo(-12, 10)
          ..close();
    canvas.drawPath(jetPath, jetPaint);

    // Windshield cockpit
    final cockPaint = Paint()..color = Colors.black87;
    final cockPath =
        Path()
          ..moveTo(8, -4)
          ..lineTo(14, 0)
          ..lineTo(8, 4)
          ..close();
    canvas.drawPath(cockPath, cockPaint);

    // Engine flame
    final firePaint = Paint()..color = Colors.deepOrange;
    final firePath =
        Path()
          ..moveTo(-15, -2)
          ..lineTo(-25, 0)
          ..lineTo(-15, 2)
          ..close();
    canvas.drawPath(firePath, firePaint);

    canvas.restore();

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _FlappyJetPainter oldDelegate) => true;
}

class _Cloud {
  double x;
  double y;
  double speed;
  double size;

  _Cloud({
    required this.x,
    required this.y,
    required this.speed,
    required this.size,
  });
}

class _Pipe {
  double x;
  double topHeight;
  double bottomHeight;
  bool passed = false;

  _Pipe({required this.x, required this.topHeight, required this.bottomHeight});
}

class _SmokeParticle {
  double x;
  double y;
  double vx;
  double vy;
  Color color;
  double life;
  double size;

  _SmokeParticle({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.color,
    required this.life,
    required this.size,
  });
}
