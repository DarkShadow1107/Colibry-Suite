import 'dart:convert';

import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';

class WeatherDbSnapshot {
  final Map<String, dynamic> weather;
  final DateTime fetchedAt;

  WeatherDbSnapshot({required this.weather, required this.fetchedAt});
}

/// Small persistent cache for forecast responses, keyed by coordinates.
/// Keeping this separate from the API service makes the refresh policy and
/// storage lifecycle independent from networking and widget publishing.
class WeatherDatabase {
  static final WeatherDatabase instance = WeatherDatabase._();
  WeatherDatabase._();

  Database? _database;
  Future<Database>? _databaseOpening;

  Future<Database> get database async {
    if (_database != null) return _database!;
    final opening = _databaseOpening;
    if (opening != null) return opening;
    final future = _openDatabase();
    _databaseOpening = future;
    try {
      return await future;
    } finally {
      if (identical(_databaseOpening, future)) _databaseOpening = null;
    }
  }

  Future<Database> _openDatabase() async {
    final dbPath = path.join(await getDatabasesPath(), 'zenith_weather.db');
    _database = await openDatabase(
      dbPath,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE weather_snapshots (
            location_key TEXT PRIMARY KEY,
            weather_json TEXT NOT NULL,
            fetched_at INTEGER NOT NULL
          )
        ''');
        await db.execute(
          'CREATE INDEX idx_weather_snapshots_fetched_at '
          'ON weather_snapshots(fetched_at)',
        );
      },
    );
    return _database!;
  }

  Future<WeatherDbSnapshot?> read(String locationKey) async {
    final db = await database;
    final rows = await db.query(
      'weather_snapshots',
      columns: ['weather_json', 'fetched_at'],
      where: 'location_key = ?',
      whereArgs: [locationKey],
      limit: 1,
    );
    if (rows.isEmpty) return null;

    try {
      final row = rows.first;
      final raw = json.decode(row['weather_json'] as String);
      if (raw is! Map) return null;
      return WeatherDbSnapshot(
        weather: Map<String, dynamic>.from(raw),
        fetchedAt: DateTime.fromMillisecondsSinceEpoch(
          row['fetched_at'] as int,
        ),
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> write(
    String locationKey,
    Map<String, dynamic> weather,
    DateTime fetchedAt,
  ) async {
    final db = await database;
    await db.insert(
      'weather_snapshots',
      {
        'location_key': locationKey,
        'weather_json': json.encode(weather),
        'fetched_at': fetchedAt.millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> remove(String locationKey) async {
    final db = await database;
    await db.delete(
      'weather_snapshots',
      where: 'location_key = ?',
      whereArgs: [locationKey],
    );
  }
}
