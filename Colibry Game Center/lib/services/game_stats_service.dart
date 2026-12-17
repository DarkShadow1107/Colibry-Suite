import 'package:shared_preferences/shared_preferences.dart';

class GameStatsService {
  static const _favoritesKey = 'game_center_favorites';
  static const _recentKey = 'game_center_recent';
  SharedPreferences? _prefs;
  final Map<String, int> _bestCache = {};
  final Map<String, int> _playedCache = {};
  Set<String> _favorites = {};
  List<String> _recent = [];
  Future<void> _writeQueue = Future<void>.value();
  Future<void>? _initQueue;

  Future<void> init() {
    final existing = _initQueue;
    if (existing != null) return existing;
    final operation = SharedPreferences.getInstance().then((prefs) {
      _prefs = prefs;
      _bestCache.clear();
      _playedCache.clear();
      _favorites =
          (prefs.getStringList(_favoritesKey) ?? const <String>[]).toSet();
      _recent =
          (prefs.getStringList(_recentKey) ?? const <String>[])
              .toSet()
              .take(6)
              .toList();
    });
    _initQueue = operation;
    return operation;
  }

  bool isFavorite(String gameId) => _favorites.contains(gameId);
  List<String> get recent => List.unmodifiable(_recent);

  Future<void> toggleFavorite(String gameId) => _enqueue(() async {
    final prefs = _prefs;
    if (prefs == null) throw StateError('Game stats are not initialized');
    final favorites = {..._favorites};
    if (!favorites.remove(gameId)) favorites.add(gameId);
    if (!await prefs.setStringList(_favoritesKey, favorites.toList())) {
      throw StateError('Could not save favorite games');
    }
    _favorites = favorites;
  });

  int best(String gameId) {
    final cached = _bestCache[gameId];
    if (cached != null) return cached;
    final value = _prefs?.getInt('game_center_best_$gameId') ?? 0;
    _bestCache[gameId] = value;
    return value;
  }

  int played(String gameId) {
    final cached = _playedCache[gameId];
    if (cached != null) return cached;
    final value = _prefs?.getInt('game_center_played_$gameId') ?? 0;
    _playedCache[gameId] = value;
    return value;
  }

  Future<void> recordPlay(String gameId) async {
    await _enqueue(() async {
      final prefs = _prefs;
      if (prefs == null) throw StateError('Game stats are not initialized');
      final value = played(gameId) + 1;
      if (!await prefs.setInt('game_center_played_$gameId', value)) {
        throw StateError('Could not persist game play count');
      }
      _playedCache[gameId] = value;
      final next =
          [gameId, ..._recent.where((id) => id != gameId)].take(6).toList();
      if (await prefs.setStringList(_recentKey, next)) _recent = next;
    });
  }

  Future<void> saveBest(String gameId, int value) async {
    await _enqueue(() async {
      if (value <= best(gameId)) return;
      final prefs = _prefs;
      if (prefs == null) throw StateError('Game stats are not initialized');
      if (!await prefs.setInt('game_center_best_$gameId', value)) {
        throw StateError('Could not persist game score');
      }
      _bestCache[gameId] = value;
    });
  }

  Future<void> saveLowerBest(String gameId, int value) async {
    await _enqueue(() async {
      if (value <= 0) return;
      final current = best(gameId);
      if (current != 0 && value >= current) return;
      final prefs = _prefs;
      if (prefs == null) throw StateError('Game stats are not initialized');
      if (!await prefs.setInt('game_center_best_$gameId', value)) {
        throw StateError('Could not persist game score');
      }
      _bestCache[gameId] = value;
    });
  }

  Future<void> flush() => _writeQueue;

  Future<void> _enqueue(Future<void> Function() operation) async {
    final next = _writeQueue.then((_) => operation());
    _writeQueue = next.then<void>((_) {}, onError: (_, __) {});
    await next;
  }
}

final gameStats = GameStatsService();
