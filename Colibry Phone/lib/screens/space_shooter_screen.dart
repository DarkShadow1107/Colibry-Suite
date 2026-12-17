import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/theme_colors.dart';

class SpaceShooterScreen extends StatefulWidget {
  const SpaceShooterScreen({super.key});

  @override
  State<SpaceShooterScreen> createState() => _SpaceShooterScreenState();
}

class _SpaceShooterScreenState extends State<SpaceShooterScreen>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final math.Random _random = math.Random();

  // Screen constraints in virtual coordinate system
  static const double _gameWidth = 360.0;
  static const double _gameHeight = 600.0;

  // Game state
  bool _isPlaying = false;
  bool _isGameOver = false;
  bool _isPaused = false;
  int _score = 0;
  int _highScore = 0;
  double _timeElapsed = 0.0;
  int _level = 1;

  // Wave system
  int _wave = 1;
  int _waveEnemiesSpawned = 0;
  bool _waveBreak = false;
  double _waveBreakTimer = 0.0;

  // Player properties
  double _playerX = _gameWidth / 2;
  final double _playerY = _gameHeight - 65;
  final double _playerWidth = 40.0;
  final double _playerHeight = 40.0;
  int _lives = 3;
  Color _shipColor = Colors.cyan;
  int _difficulty = 1;
  int _shipClass = 0;
  static const _difficulties = ['Cruise', 'Normal', 'Hard'];
  static const _shipClasses = ['Swift', 'Striker', 'Tank'];
  final List<Color> _shipColors = const [
    Colors.cyan,
    Colors.greenAccent,
    Colors.purpleAccent,
    Colors.orangeAccent,
    Colors.white,
  ];

  // Power-up durations
  double _shieldDuration = 0.0;
  double _doubleShotDuration = 0.0;
  double _fireRateDuration = 0.0;
  double _lastFireTime = 0.0;

  // Game Entities
  final List<_Star> _stars = [];
  final List<_Laser> _lasers = [];
  final List<_Enemy> _enemies = [];
  final List<_PowerUp> _powerUps = [];
  final List<_ExplosionParticle> _particles = [];
  final List<_FloatText> _floatTexts = [];

  // Feedback systems
  double _shakeIntensity = 0.0;

  @override
  void initState() {
    super.initState();
    _loadHighScore();

    // Initialize background stars
    for (int i = 0; i < 40; i++) {
      _stars.add(
        _Star(
          x: _random.nextDouble() * _gameWidth,
          y: _random.nextDouble() * _gameHeight,
          speed: _random.nextDouble() * 1.5 + 0.5,
          size: _random.nextDouble() * 2.0 + 0.5,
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
      _highScore = prefs.getInt('space_shooter_high_score') ?? 0;
    });
  }

  Future<void> _saveHighScore() async {
    if (_score > _highScore) {
      _highScore = _score;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('space_shooter_high_score', _highScore);
    }
  }

  void _startGame() {
    setState(() {
      _isPlaying = true;
      _isGameOver = false;
      _isPaused = false;
      _score = 0;
      _lives = _shipClass == 2 ? 4 : 3;
      _playerX = _gameWidth / 2;
      _level = 1;
      _wave = 1;
      _waveEnemiesSpawned = 0;
      _waveBreak = false;
      _waveBreakTimer = 0.0;
      _shieldDuration = 1.5; // Quick shield on start
      _doubleShotDuration = 0.0;
      _fireRateDuration = 0.0;
      _timeElapsed = 0.0;
      _lastFireTime = 0.0;
      _enemies.clear();
      _lasers.clear();
      _powerUps.clear();
      _particles.clear();
      _floatTexts.clear();
    });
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
      _updateBackground(dt);

      if (_isPlaying && !_isPaused && !_isGameOver) {
        _timeElapsed += dt;
        _updateGame(dt);
      }
    });
  }

  void _updateBackground(double dt) {
    // Parallax background
    for (final star in _stars) {
      star.y += star.speed * (dt * 60);
      if (star.y > _gameHeight) {
        star.y = 0;
        star.x = _random.nextDouble() * _gameWidth;
      }
    }

    // Update floating texts
    for (int i = _floatTexts.length - 1; i >= 0; i--) {
      final ft = _floatTexts[i];
      ft.life -= dt;
      ft.y -= 25.0 * dt;
      if (ft.life <= 0) {
        _floatTexts.removeAt(i);
      }
    }

    // Update particles
    for (int i = _particles.length - 1; i >= 0; i--) {
      final p = _particles[i];
      p.life -= dt;
      p.x += p.vx * dt;
      p.y += p.vy * dt;
      if (p.life <= 0) {
        _particles.removeAt(i);
      }
    }

    // Decay screen shake
    if (_shakeIntensity > 0) {
      _shakeIntensity -= dt * 15.0;
      if (_shakeIntensity < 0) _shakeIntensity = 0;
    }
  }

  void _updateGame(double dt) {
    // Update power-up durations
    if (_shieldDuration > 0) _shieldDuration -= dt;
    if (_doubleShotDuration > 0) _doubleShotDuration -= dt;
    if (_fireRateDuration > 0) _fireRateDuration -= dt;

    // Automatic fire
    final classFireBonus =
        _shipClass == 1
            ? -0.05
            : _shipClass == 2
            ? 0.04
            : 0.0;
    final double fireRate =
        (_fireRateDuration > 0 ? 0.12 : 0.28) + classFireBonus;
    if (_timeElapsed - _lastFireTime >= fireRate) {
      _fireLaser();
      _lastFireTime = _timeElapsed;
    }

    // Level up check
    final newLevel = (_score ~/ 100) + 1;
    if (newLevel > _level) {
      _level = newLevel;
      _floatTexts.add(
        _FloatText(
          _gameWidth / 2,
          _gameHeight / 2,
          'LEVEL UP!',
          colors: Colors.white,
          scale: 2.2,
        ),
      );
    }

    // Wave logic
    if (_waveBreak) {
      _waveBreakTimer -= dt;
      if (_waveBreakTimer <= 0) {
        _waveBreak = false;
        _wave++;
        _waveEnemiesSpawned = 0;
      }
    } else {
      final int waveTarget = _level + 2 + _wave ~/ 2 + _difficulty;
      // Spawn enemies in wave
      final spawnWindow = math.max(
        0.42,
        1.15 - _difficulty * 0.18 - _wave * 0.025,
      );
      if (_waveEnemiesSpawned < waveTarget &&
          _random.nextDouble() < (1 / (spawnWindow * 60))) {
        _spawnEnemy();
        _waveEnemiesSpawned++;
      }
      // Check if wave cleared (all spawned and none on screen)
      if (_waveEnemiesSpawned >= waveTarget && _enemies.isEmpty) {
        _waveBreak = true;
        _waveBreakTimer = 2.0;
      }
    }

    // Update lasers
    for (int i = _lasers.length - 1; i >= 0; i--) {
      final l = _lasers[i];
      l.y -= 450 * dt;
      if (l.y < -10) {
        _lasers.removeAt(i);
      }
    }

    // Update enemies
    for (int i = _enemies.length - 1; i >= 0; i--) {
      final enemy = _enemies[i];
      enemy.y += enemy.speed * (dt * 60);

      // Enemy moves off screen
      if (enemy.y > _gameHeight + 20) {
        _enemies.removeAt(i);
        continue;
      }

      // Check collision with player
      if (_shieldDuration <= 0) {
        final shipHitSize =
            _shipClass == 0 ? _playerWidth / 4.0 : _playerWidth / 3.2;
        final dist = math.sqrt(
          math.pow(enemy.x - _playerX, 2) + math.pow(enemy.y - _playerY, 2),
        );
        if (dist < (enemy.size / 2 + shipHitSize)) {
          _enemies.removeAt(i);
          _damagePlayer();
          continue;
        }
      }

      // Check collision with lasers
      bool enemyDestroyed = false;
      for (int j = _lasers.length - 1; j >= 0; j--) {
        final l = _lasers[j];
        final dist = math.sqrt(
          math.pow(enemy.x - l.x, 2) + math.pow(enemy.y - l.y, 2),
        );
        if (dist < (enemy.size / 1.8 + 6)) {
          _lasers.removeAt(j);
          enemy.hp--;

          // Hit particle
          _spawnParticles(l.x, l.y, 3, Colors.cyanAccent);

          if (enemy.hp <= 0) {
            _score += enemy.points;
            _floatTexts.add(
              _FloatText(
                enemy.x,
                enemy.y,
                '+${enemy.points}',
                colors: Colors.yellowAccent,
              ),
            );
            _spawnExplosion(
              enemy.x,
              enemy.y,
              enemy.type == _EnemyType.boss ? 25 : 12,
              enemy.color,
            );

            // Drop power-up randomly
            if (_random.nextDouble() <
                0.15 + (enemy.type == _EnemyType.boss ? 0.5 : 0)) {
              _spawnPowerUp(enemy.x, enemy.y);
            }

            _enemies.removeAt(i);
            enemyDestroyed = true;
          }
          break;
        }
      }
      if (enemyDestroyed) continue;
    }

    // Update powerups
    for (int i = _powerUps.length - 1; i >= 0; i--) {
      final p = _powerUps[i];
      p.y += 120 * dt;

      if (p.y > _gameHeight + 20) {
        _powerUps.removeAt(i);
        continue;
      }

      // Collision with player
      final dist = math.sqrt(
        math.pow(p.x - _playerX, 2) + math.pow(p.y - _playerY, 2),
      );
      if (dist < (15 + _playerWidth / 2)) {
        _collectPowerUp(p);
        _powerUps.removeAt(i);
      }
    }
  }

  void _fireLaser() {
    if (_doubleShotDuration > 0) {
      _lasers.add(_Laser(x: _playerX - 12, y: _playerY - 10));
      _lasers.add(_Laser(x: _playerX + 12, y: _playerY - 10));
    } else {
      _lasers.add(_Laser(x: _playerX, y: _playerY - 15));
    }
  }

  void _spawnEnemy() {
    final double sizeRand = _random.nextDouble();
    _EnemyType type;
    Color color;
    double speed;
    double size;
    int hp;
    int points;

    final difficultySpeed = 0.35 * _difficulty;
    if (sizeRand < 0.10 + _difficulty * 0.02 && _score > 120) {
      type = _EnemyType.boss;
      color = Colors.purpleAccent;
      speed = 1.0 + difficultySpeed * 0.4;
      size = 50.0;
      hp = 4 + _difficulty;
      points = 50;
    } else if (sizeRand < 0.35 + _difficulty * 0.05 && _score > 50) {
      type = _EnemyType.fast;
      color = Colors.amberAccent;
      speed = 3.5 + difficultySpeed;
      size = 20.0;
      hp = 1;
      points = 20;
    } else {
      type = _EnemyType.normal;
      color = Colors.redAccent;
      speed = 1.7 + difficultySpeed + (_score * 0.001);
      size = 32.0;
      hp = 2 + (_difficulty == 2 && _wave > 3 ? 1 : 0);
      points = 10;
    }

    _enemies.add(
      _Enemy(
        x: _random.nextDouble() * (_gameWidth - 40) + 20,
        y: -size,
        speed: speed,
        size: size,
        color: color,
        hp: hp,
        points: points,
        type: type,
      ),
    );
  }

  void _spawnPowerUp(double x, double y) {
    final r = _random.nextDouble();
    _PowerUpType type;
    Color color;

    if (r < 0.25) {
      type = _PowerUpType.shield;
      color = Colors.cyanAccent;
    } else if (r < 0.50) {
      type = _PowerUpType.doubleShot;
      color = const Color(0xFFFF00FF);
    } else if (r < 0.75) {
      type = _PowerUpType.fireRate;
      color = Colors.greenAccent;
    } else {
      type = _PowerUpType.lifeRestore;
      color = Colors.redAccent;
    }

    _powerUps.add(_PowerUp(x: x, y: y, type: type, color: color));
  }

  void _collectPowerUp(_PowerUp p) {
    _floatTexts.add(
      _FloatText(_playerX, _playerY - 20, p.type.label, colors: p.color),
    );
    _spawnParticles(p.x, p.y, 10, p.color);

    switch (p.type) {
      case _PowerUpType.shield:
        _shieldDuration = 6.0;
        break;
      case _PowerUpType.doubleShot:
        _doubleShotDuration = 8.0;
        break;
      case _PowerUpType.fireRate:
        _fireRateDuration = 8.0;
        break;
      case _PowerUpType.lifeRestore:
        if (_lives < 3) {
          _lives++;
          _floatTexts.add(
            _FloatText(
              _playerX,
              _playerY - 40,
              '+1 LIFE',
              colors: Colors.redAccent,
            ),
          );
        } else {
          _score += 25;
          _floatTexts.add(
            _FloatText(
              _playerX,
              _playerY - 40,
              '+25 SCORE',
              colors: Colors.redAccent,
            ),
          );
        }
        break;
    }
  }

  void _damagePlayer() {
    _lives--;
    _shakeIntensity = 8.0;
    _spawnExplosion(_playerX, _playerY, 20, Colors.redAccent);
    _floatTexts.add(
      _FloatText(_playerX, _playerY - 25, '-1 LIFE', colors: Colors.redAccent),
    );

    if (_lives <= 0) {
      _isGameOver = true;
      _saveHighScore();
    } else {
      // Temporary invul
      _shieldDuration = 2.0;
    }
  }

  void _spawnExplosion(double x, double y, int count, Color color) {
    _spawnParticles(x, y, count, color);
  }

  void _spawnParticles(double x, double y, int count, Color color) {
    for (int i = 0; i < count; i++) {
      final angle = _random.nextDouble() * math.pi * 2;
      final speed = _random.nextDouble() * 120 + 40;
      _particles.add(
        _ExplosionParticle(
          x: x,
          y: y,
          vx: math.cos(angle) * speed,
          vy: math.sin(angle) * speed,
          color: color,
          size: _random.nextDouble() * 3.5 + 1.0,
          life: _random.nextDouble() * 0.4 + 0.2,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Scaffold(
      backgroundColor: const Color(
        0xFF070B19,
      ), // Immersive deep space background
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
                      color: Colors.white70,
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
                      color: Colors.white70,
                    ),
                    onPressed: _isPlaying && !_isGameOver ? _togglePause : null,
                  ),
                ],
              ),
            ),

            // Lives indicators, wave & powerups
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Lives & Level/Wave
                  Row(
                    children: [
                      ...List.generate(3, (i) {
                        return Icon(
                          Icons.favorite_rounded,
                          color: i < _lives ? Colors.redAccent : Colors.white24,
                          size: 20,
                        );
                      }),
                      const SizedBox(width: 12),
                      Text(
                        'Lv$_level W$_wave',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          fontFamily: 'monospace',
                        ),
                      ),
                      if (_waveBreak)
                        Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: Text(
                            'Next wave in ${_waveBreakTimer.toStringAsFixed(1)}s',
                            style: const TextStyle(
                              color: Colors.amber,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              fontFamily: 'monospace',
                            ),
                          ),
                        ),
                    ],
                  ),
                  // Active powerups bar
                  Row(
                    children: [
                      if (_shieldDuration > 0)
                        _PowerUpIndicator(
                          icon: Icons.shield,
                          color: Colors.cyanAccent,
                          text: '${_shieldDuration.toStringAsFixed(1)}s',
                        ),
                      if (_doubleShotDuration > 0)
                        _PowerUpIndicator(
                          icon: Icons.flash_on,
                          color: const Color(0xFFFF00FF),
                          text: '${_doubleShotDuration.toStringAsFixed(1)}s',
                        ),
                      if (_fireRateDuration > 0)
                        _PowerUpIndicator(
                          icon: Icons.speed,
                          color: Colors.greenAccent,
                          text: '${_fireRateDuration.toStringAsFixed(1)}s',
                        ),
                    ],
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
                      onPanUpdate: (details) {
                        if (!_isPlaying || _isPaused || _isGameOver) return;
                        // Map movement correctly inside container size
                        final renderBox =
                            context.findRenderObject() as RenderBox?;
                        if (renderBox != null) {
                          final widthRatio = _gameWidth / renderBox.size.width;
                          setState(() {
                            _playerX = (_playerX +
                                    details.delta.dx * widthRatio * 1.5)
                                .clamp(20.0, _gameWidth - 20.0);
                          });
                        }
                      },
                      child: Container(
                        decoration: BoxDecoration(
                          color: const Color(0xFF0B122C),
                          border: Border.all(color: Colors.white12, width: 1.5),
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [
                            BoxShadow(
                              color: colors.accent.withAlpha(20),
                              blurRadius: 20,
                              spreadRadius: 2,
                            ),
                          ],
                        ),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            CustomPaint(
                              painter: _SpaceShooterPainter(
                                stars: _stars,
                                lasers: _lasers,
                                enemies: _enemies,
                                powerUps: _powerUps,
                                particles: _particles,
                                floatTexts: _floatTexts,
                                playerX: _playerX,
                                playerY: _playerY,
                                playerWidth: _playerWidth,
                                playerHeight: _playerHeight,
                                shieldActive: _shieldDuration > 0,
                                shakeIntensity: _shakeIntensity,
                                gameWidth: _gameWidth,
                                gameHeight: _gameHeight,
                                shipColor: _shipColor,
                              ),
                            ),

                            // Overlay UI
                            if (!_isPlaying)
                              _buildStartOverlay(
                                onTap: _startGame,
                                colors: colors,
                              ),
                            if (_isGameOver)
                              _buildOverlayPanel(
                                title: 'GAME OVER',
                                subtitle: 'Your Final Score: $_score',
                                buttonText: 'PLAY AGAIN',
                                color: Colors.redAccent,
                                icon: Icons.gpp_bad_rounded,
                                onTap: _startGame,
                              ),
                            if (_isPaused)
                              _buildOverlayPanel(
                                title: 'PAUSED',
                                subtitle: 'Score: $_score',
                                buttonText: 'RESUME',
                                color: Colors.amber,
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

  Widget _buildStartOverlay({
    required VoidCallback onTap,
    required AppSemanticColors colors,
  }) {
    return Container(
      color: Colors.black87,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.rocket_launch_rounded,
                size: 54,
                color: Colors.cyanAccent,
              ),
              const SizedBox(height: 16),
              const Text(
                'SPACE ORBIT',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 28,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 2,
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'Swipe anywhere to slide the spaceship.\nAvoid meteorites and blast aliens!',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white60,
                  fontSize: 13,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'Mission',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                children: List.generate(_difficulties.length, (i) {
                  final selected = _difficulty == i;
                  return ChoiceChip(
                    label: Text(_difficulties[i]),
                    selected: selected,
                    onSelected: (_) => setState(() => _difficulty = i),
                    selectedColor: Colors.cyanAccent.withAlpha(70),
                    labelStyle: TextStyle(
                      color: selected ? Colors.white : Colors.white70,
                      fontWeight: FontWeight.bold,
                    ),
                  );
                }),
              ),
              const SizedBox(height: 16),
              const Text(
                'Ship Class',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                children: List.generate(_shipClasses.length, (i) {
                  final selected = _shipClass == i;
                  return ChoiceChip(
                    label: Text(_shipClasses[i]),
                    selected: selected,
                    onSelected: (_) => setState(() => _shipClass = i),
                    selectedColor: Colors.purpleAccent.withAlpha(70),
                    labelStyle: TextStyle(
                      color: selected ? Colors.white : Colors.white70,
                      fontWeight: FontWeight.bold,
                    ),
                  );
                }),
              ),
              const SizedBox(height: 16),
              const Text(
                'Ship Color',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children:
                    _shipColors.map((c) {
                      final selected = _shipColor == c;
                      return GestureDetector(
                        onTap: () => setState(() => _shipColor = c),
                        child: Container(
                          margin: const EdgeInsets.symmetric(horizontal: 6),
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: c,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color:
                                  selected ? Colors.white : Colors.transparent,
                              width: 2.5,
                            ),
                            boxShadow:
                                selected
                                    ? [
                                      BoxShadow(
                                        color: c.withAlpha(180),
                                        blurRadius: 10,
                                        spreadRadius: 2,
                                      ),
                                    ]
                                    : null,
                          ),
                        ),
                      );
                    }).toList(),
              ),
              const SizedBox(height: 30),
              ElevatedButton(
                onPressed: onTap,
                style: ElevatedButton.styleFrom(
                  backgroundColor: colors.accent,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 36,
                    vertical: 14,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  elevation: 8,
                ),
                child: const Text(
                  'PLAY NOW',
                  style: TextStyle(
                    fontSize: 15,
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
                  fontSize: 28,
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
                  foregroundColor: Colors.white,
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
                    fontSize: 15,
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

class _PowerUpIndicator extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String text;

  const _PowerUpIndicator({
    required this.icon,
    required this.color,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(left: 6),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withAlpha(35),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withAlpha(120), width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 12),
          const SizedBox(width: 4),
          Text(
            text,
            style: TextStyle(
              color: color,
              fontSize: 10,
              fontWeight: FontWeight.bold,
              fontFamily: 'monospace',
            ),
          ),
        ],
      ),
    );
  }
}

class _SpaceShooterPainter extends CustomPainter {
  final List<_Star> stars;
  final List<_Laser> lasers;
  final List<_Enemy> enemies;
  final List<_PowerUp> powerUps;
  final List<_ExplosionParticle> particles;
  final List<_FloatText> floatTexts;
  final double playerX;
  final double playerY;
  final double playerWidth;
  final double playerHeight;
  final bool shieldActive;
  final double shakeIntensity;
  final double gameWidth;
  final double gameHeight;
  final Color shipColor;

  _SpaceShooterPainter({
    required this.stars,
    required this.lasers,
    required this.enemies,
    required this.powerUps,
    required this.particles,
    required this.floatTexts,
    required this.playerX,
    required this.playerY,
    required this.playerWidth,
    required this.playerHeight,
    required this.shieldActive,
    required this.shakeIntensity,
    required this.gameWidth,
    required this.gameHeight,
    required this.shipColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // Map virtual coordinates to physical canvas coordinates
    final double scaleX = size.width / gameWidth;
    final double scaleY = size.height / gameHeight;

    canvas.save();
    canvas.scale(scaleX, scaleY);

    // Apply screen shake
    if (shakeIntensity > 0) {
      final random = math.Random();
      final dx = (random.nextDouble() * 2 - 1) * shakeIntensity;
      final dy = (random.nextDouble() * 2 - 1) * shakeIntensity;
      canvas.translate(dx, dy);
    }

    // Paint background stars
    final starPaint = Paint()..color = Colors.white;
    for (final star in stars) {
      starPaint.color = Colors.white.withAlpha(
        (star.speed * 85).round().clamp(50, 255),
      );
      canvas.drawCircle(Offset(star.x, star.y), star.size, starPaint);
    }

    // Draw power-ups
    for (final p in powerUps) {
      final pPaint =
          Paint()
            ..color = p.color
            ..style = PaintingStyle.fill;

      // Floating glowing circle
      canvas.drawCircle(Offset(p.x, p.y), 11, pPaint);

      // White inner indicator
      final whitePaint = Paint()..color = Colors.white;
      canvas.drawCircle(Offset(p.x, p.y), 4, whitePaint);

      // Subtle ring outline
      final ringPaint =
          Paint()
            ..color = p.color.withAlpha(120)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.0;
      canvas.drawCircle(Offset(p.x, p.y), 15, ringPaint);
    }

    // Paint Lasers
    final laserPaint =
        Paint()
          ..color = Colors.cyanAccent
          ..strokeWidth = 3.0
          ..strokeCap = StrokeCap.round;
    for (final l in lasers) {
      canvas.drawLine(Offset(l.x, l.y), Offset(l.x, l.y - 12), laserPaint);

      // Draw neon glow
      final glowPaint =
          Paint()
            ..color = Colors.cyanAccent.withAlpha(90)
            ..strokeWidth = 7.0
            ..strokeCap = StrokeCap.round;
      canvas.drawLine(Offset(l.x, l.y + 2), Offset(l.x, l.y - 14), glowPaint);
    }

    // Paint Enemies
    for (final enemy in enemies) {
      final enemyPaint =
          Paint()
            ..color = enemy.color
            ..style = PaintingStyle.fill;

      if (enemy.type == _EnemyType.boss) {
        // Draw elegant circular alien boss with spikes
        canvas.drawCircle(Offset(enemy.x, enemy.y), enemy.size / 2, enemyPaint);

        // Draw boss red core
        final corePaint = Paint()..color = Colors.white;
        canvas.drawCircle(Offset(enemy.x, enemy.y), enemy.size / 5, corePaint);

        // Draw shield ring
        final shieldPaint =
            Paint()
              ..color = enemy.color.withAlpha(100)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 3.0;
        canvas.drawCircle(
          Offset(enemy.x, enemy.y),
          enemy.size * 0.7,
          shieldPaint,
        );
      } else if (enemy.type == _EnemyType.fast) {
        // Fast triangle fighter
        final path =
            Path()
              ..moveTo(enemy.x, enemy.y + enemy.size / 2)
              ..lineTo(enemy.x - enemy.size / 2, enemy.y - enemy.size / 2)
              ..lineTo(enemy.x + enemy.size / 2, enemy.y - enemy.size / 2)
              ..close();
        canvas.drawPath(path, enemyPaint);
      } else {
        // Normal meteor rock: draw an irregular polygon
        final rockPath = Path();
        final points = 8;
        final random = math.Random(enemy.x.round());
        for (int i = 0; i < points; i++) {
          final angle = (i * 2 * math.pi) / points;
          final radius = (enemy.size / 2) * (0.85 + random.nextDouble() * 0.3);
          final px = enemy.x + math.cos(angle) * radius;
          final py = enemy.y + math.sin(angle) * radius;
          if (i == 0) {
            rockPath.moveTo(px, py);
          } else {
            rockPath.lineTo(px, py);
          }
        }
        rockPath.close();
        canvas.drawPath(rockPath, enemyPaint);

        // Cracks on meteorite
        final crackPaint =
            Paint()
              ..color = Colors.black26
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.5;
        canvas.drawLine(
          Offset(enemy.x - 4, enemy.y - 4),
          Offset(enemy.x + 3, enemy.y + 3),
          crackPaint,
        );
      }
    }

    // Paint Particles
    for (final p in particles) {
      final pPaint =
          Paint()
            ..color = p.color.withAlpha(
              (p.life / 0.5 * 255).round().clamp(0, 255),
            );
      canvas.drawCircle(Offset(p.x, p.y), p.size, pPaint);
    }

    // Paint player ship
    final playerPaint =
        Paint()
          ..color = shipColor
          ..style = PaintingStyle.fill;

    // Draw main ship body (futuristic arrow delta wing)
    final shipPath =
        Path()
          ..moveTo(playerX, playerY - playerHeight / 2) // nose
          ..lineTo(
            playerX - playerWidth / 2,
            playerY + playerHeight / 2,
          ) // left wing tip
          ..lineTo(
            playerX - playerWidth / 6,
            playerY + playerHeight / 4,
          ) // left rear indent
          ..lineTo(
            playerX + playerWidth / 6,
            playerY + playerHeight / 4,
          ) // right rear indent
          ..lineTo(
            playerX + playerWidth / 2,
            playerY + playerHeight / 2,
          ) // right wing tip
          ..close();
    canvas.drawPath(shipPath, playerPaint);

    // Engine blue flame glow
    final flamePaint =
        Paint()
          ..color = Colors.orangeAccent
          ..style = PaintingStyle.fill;
    final flamePath =
        Path()
          ..moveTo(playerX - playerWidth / 6, playerY + playerHeight / 4)
          ..lineTo(playerX, playerY + playerHeight / 1.5)
          ..lineTo(playerX + playerWidth / 6, playerY + playerHeight / 4)
          ..close();
    canvas.drawPath(flamePath, flamePaint);

    // Ship metallic highlight
    final highlightPaint = Paint()..color = Colors.white70;
    canvas.drawCircle(
      Offset(playerX, playerY - 3),
      playerWidth / 8,
      highlightPaint,
    );

    // Draw shield bubble if active
    if (shieldActive) {
      final shieldPaint =
          Paint()
            ..color = Colors.cyanAccent.withAlpha(70)
            ..style = PaintingStyle.fill;
      canvas.drawCircle(
        Offset(playerX, playerY),
        playerWidth * 0.8,
        shieldPaint,
      );

      final shieldRing =
          Paint()
            ..color = Colors.cyanAccent
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.0;
      canvas.drawCircle(
        Offset(playerX, playerY),
        playerWidth * 0.8,
        shieldRing,
      );
    }

    // Draw float texts
    for (final ft in floatTexts) {
      final textSpan = TextSpan(
        text: ft.text,
        style: TextStyle(
          color: ft.colors.withAlpha(
            (ft.life / 1.0 * 255).round().clamp(0, 255),
          ),
          fontSize: 14 * ft.scale,
          fontWeight: FontWeight.w900,
          fontFamily: 'monospace',
        ),
      );
      final textPainter = TextPainter(
        text: textSpan,
        textDirection: TextDirection.ltr,
      );
      textPainter.layout();
      textPainter.paint(
        canvas,
        Offset(ft.x - textPainter.width / 2, ft.y - textPainter.height / 2),
      );
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _SpaceShooterPainter oldDelegate) => true;
}

// Data models
class _Star {
  double x;
  double y;
  double speed;
  double size;

  _Star({
    required this.x,
    required this.y,
    required this.speed,
    required this.size,
  });
}

class _Laser {
  double x;
  double y;

  _Laser({required this.x, required this.y});
}

enum _EnemyType { normal, fast, boss }

class _Enemy {
  double x;
  double y;
  double speed;
  double size;
  Color color;
  int hp;
  int points;
  _EnemyType type;

  _Enemy({
    required this.x,
    required this.y,
    required this.speed,
    required this.size,
    required this.color,
    required this.hp,
    required this.points,
    required this.type,
  });
}

enum _PowerUpType {
  shield('SHIELD'),
  doubleShot('DOUBLE SHOT'),
  fireRate('FIRE BOOST'),
  lifeRestore('LIFE');

  final String label;
  const _PowerUpType(this.label);
}

class _PowerUp {
  double x;
  double y;
  _PowerUpType type;
  Color color;

  _PowerUp({
    required this.x,
    required this.y,
    required this.type,
    required this.color,
  });
}

class _ExplosionParticle {
  double x;
  double y;
  double vx;
  double vy;
  Color color;
  double size;
  double life;

  _ExplosionParticle({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.color,
    required this.size,
    required this.life,
  });
}

class _FloatText {
  double x;
  double y;
  String text;
  double life;
  Color colors;
  double scale;

  _FloatText(
    this.x,
    this.y,
    this.text, {
    this.colors = Colors.white,
    this.scale = 1.0,
  }) : life = 1.0;
}
