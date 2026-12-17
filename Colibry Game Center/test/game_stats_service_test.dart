import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zenith_game_center/services/game_stats_service.dart';

void main() {
  test('serializes play counts and keeps the highest score', () async {
    SharedPreferences.setMockInitialValues({});
    final stats = GameStatsService();
    await stats.init();

    await Future.wait([
      stats.recordPlay('tetris'),
      stats.recordPlay('tetris'),
      stats.recordPlay('tetris'),
    ]);
    await stats.saveBest('tetris', 18);
    await stats.saveBest('tetris', 12);
    await Future.wait([
      stats.toggleFavorite('tetris'),
      stats.toggleFavorite('memory'),
      stats.toggleFavorite('tetris'),
    ]);
    await stats.flush();

    expect(stats.played('tetris'), 3);
    expect(stats.best('tetris'), 18);
    final restarted = GameStatsService();
    await restarted.init();
    expect(restarted.isFavorite('tetris'), isFalse);
    expect(restarted.isFavorite('memory'), isTrue);
    expect(restarted.recent, ['tetris']);
  });

  test(
    'lower-is-better scores do not replace an existing lower score',
    () async {
      SharedPreferences.setMockInitialValues({});
      final stats = GameStatsService();
      await stats.init();

      await stats.saveLowerBest('memory', 20);
      await stats.saveLowerBest('memory', 24);
      await stats.saveLowerBest('memory', 12);

      expect(stats.best('memory'), 12);
    },
  );
}
