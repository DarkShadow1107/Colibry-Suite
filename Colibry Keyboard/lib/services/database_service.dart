import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/clipboard_item.dart';
import 'clipboard_store.dart';

typedef DatabaseOpener = Future<Database> Function();

/// SQLite-backed clipboard storage.
///
/// The database is opened lazily and the in-flight future is shared, so two
/// callers arriving at startup cannot race to create separate connections.
class DatabaseService implements ClipboardStore {
  DatabaseService({DatabaseOpener? opener}) : _opener = opener ?? _openDefault;

  static const _databaseName = 'zenith_keyboard.db';
  static const _databaseVersion = 1;
  static const _table = 'clipboard';

  final DatabaseOpener _opener;
  Future<Database>? _databaseFuture;

  Future<Database> get database async {
    final inFlight = _databaseFuture;
    if (inFlight != null) return inFlight;

    final opening = _opener();
    _databaseFuture = opening;
    try {
      return await opening;
    } catch (_) {
      if (identical(_databaseFuture, opening)) _databaseFuture = null;
      rethrow;
    }
  }

  static Future<Database> _openDefault() async {
    final databasesPath = await getDatabasesPath();
    return openDatabase(
      p.join(databasesPath, _databaseName),
      version: _databaseVersion,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE IF NOT EXISTS $_table (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            text TEXT NOT NULL,
            created_at TEXT NOT NULL,
            is_pinned INTEGER NOT NULL DEFAULT 0,
            source_app TEXT,
            is_favorite INTEGER NOT NULL DEFAULT 0
          )
        ''');
        await db.execute(
          'CREATE INDEX IF NOT EXISTS idx_clipboard_created ON $_table(created_at DESC)',
        );
        await db.execute(
          'CREATE INDEX IF NOT EXISTS idx_clipboard_favorite ON $_table(is_favorite DESC)',
        );
      },
    );
  }

  @override
  Future<int> insertClipboardItem(ClipboardItem item) async {
    final db = await database;
    final values = item.toMap()..remove('id');
    return db.insert(_table, values);
  }

  @override
  Future<List<ClipboardItem>> getClipboardHistory({int limit = 100}) async {
    if (limit <= 0) return const [];
    final db = await database;
    final safeLimit = limit.clamp(1, 500).toInt();
    final maps = await db.query(
      _table,
      orderBy: 'is_pinned DESC, created_at DESC',
      limit: safeLimit,
    );
    return maps.map(ClipboardItem.fromMap).toList(growable: false);
  }

  @override
  Future<void> togglePin(int id, bool pinned) async {
    final db = await database;
    await db.update(
      _table,
      {'is_pinned': pinned ? 1 : 0},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  @override
  Future<void> toggleFavorite(int id, bool favorite) async {
    final db = await database;
    await db.update(
      _table,
      {'is_favorite': favorite ? 1 : 0},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  @override
  Future<void> deleteItem(int id) async {
    final db = await database;
    await db.delete(_table, where: 'id = ?', whereArgs: [id]);
  }

  @override
  Future<void> clearHistory() async {
    final db = await database;
    await db.delete(_table, where: 'is_pinned = 0');
  }

  @override
  Future<bool> hasDuplicate(String text) async {
    final db = await database;
    final result = await db.query(
      _table,
      columns: const ['id'],
      where: 'text = ?',
      whereArgs: [text],
      limit: 1,
    );
    return result.isNotEmpty;
  }

  @override
  Future<int> getItemCount() async {
    final db = await database;
    final result = await db.rawQuery('SELECT COUNT(*) FROM $_table');
    return Sqflite.firstIntValue(result) ?? 0;
  }

  Future<void> close() async {
    final inFlight = _databaseFuture;
    _databaseFuture = null;
    if (inFlight == null) return;
    final database = await inFlight;
    await database.close();
  }
}
