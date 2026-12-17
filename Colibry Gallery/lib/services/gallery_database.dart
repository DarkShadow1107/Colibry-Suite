import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart' as p;

import '../models/album.dart';

/// Local, embedded, file-based SQLite store for Gallery's
/// structured data: user-created albums + their membership, favorites,
/// and hidden-media flags. (Redis would be wrong here — it's a networked
/// server; SQLite is the correct embedded choice for an on-device app.)
class GalleryDatabase {
  static final GalleryDatabase instance = GalleryDatabase._();
  static Database? _db;
  static Future<Database>? _opening;

  GalleryDatabase._();

  Future<Database> get database async {
    final existing = _db;
    if (existing != null) return existing;

    final opening = _opening ??= _open();
    try {
      return _db = await opening;
    } finally {
      if (identical(_opening, opening)) _opening = null;
    }
  }

  Future<Database> _open() async {
    final dir = await getDatabasesPath();
    final dbPath = p.join(dir, 'zenith_gallery.db');
    return openDatabase(
      dbPath,
      version: 1,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE user_albums(
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        created_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE album_items(
        album_id TEXT NOT NULL,
        media_id TEXT NOT NULL,
        PRIMARY KEY(album_id, media_id)
      )
    ''');
    await db.execute('''
      CREATE TABLE favorites(
        media_id TEXT PRIMARY KEY
      )
    ''');
    await db.execute('''
      CREATE TABLE hidden(
        media_id TEXT PRIMARY KEY
      )
    ''');
  }

  Future<void> _onUpgrade(Database db, int oldV, int newV) async {
    // Future migrations go here.
  }

  // ---- User albums ----

  Future<void> insertAlbum(Album album) async {
    final db = await database;
    await db.insert('user_albums', {
      'id': album.id,
      'name': album.name,
      'created_at': album.createdAt.toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> updateAlbumName(String id, String name) async {
    final db = await database;
    await db.update(
      'user_albums',
      {'name': name},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> deleteAlbum(String id) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('user_albums', where: 'id = ?', whereArgs: [id]);
      await txn.delete('album_items', where: 'album_id = ?', whereArgs: [id]);
    });
  }

  /// Removes references only after the owning media operation has succeeded.
  /// A filesystem/MediaStore failure must not make favorites or album
  /// membership disappear from the local database.
  Future<void> removeMediaReferences(Iterable<String> mediaIds) async {
    final ids = mediaIds.toSet().where((id) => id.isNotEmpty).toList();
    if (ids.isEmpty) return;
    final db = await database;
    final placeholders = List.filled(ids.length, '?').join(',');
    await db.transaction((txn) async {
      for (final table in ['album_items', 'favorites', 'hidden']) {
        final column = table == 'album_items' ? 'media_id' : 'media_id';
        await txn.delete(
          table,
          where: '$column IN ($placeholders)',
          whereArgs: ids,
        );
      }
    });
  }

  Future<List<Album>> getUserAlbums() async {
    final db = await database;
    final rows = await db.query('user_albums', orderBy: 'created_at ASC');
    return rows
        .map(
          (r) => Album(
            id: r['id'] as String,
            name: r['name'] as String,
            createdAt: DateTime.parse(r['created_at'] as String),
            isAuto: false,
          ),
        )
        .toList();
  }

  Future<Map<String, Set<String>>> getAlbumItems() async {
    final db = await database;
    final rows = await db.query('album_items');
    final map = <String, Set<String>>{};
    for (final r in rows) {
      final aid = r['album_id'] as String;
      final mid = r['media_id'] as String;
      map.putIfAbsent(aid, () => <String>{}).add(mid);
    }
    return map;
  }

  /// Returns the set of media ids belonging to [albumId].
  Future<Set<String>> getAlbumItemIds(String albumId) async {
    final db = await database;
    final rows = await db.query(
      'album_items',
      columns: ['media_id'],
      where: 'album_id = ?',
      whereArgs: [albumId],
    );
    return rows.map((r) => r['media_id'] as String).toSet();
  }

  Future<void> addItemsToAlbum(String albumId, List<String> mediaIds) async {
    if (mediaIds.isEmpty) return;
    final db = await database;
    final batch = db.batch();
    for (final mid in mediaIds) {
      batch.insert('album_items', {
        'album_id': albumId,
        'media_id': mid,
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
    }
    await batch.commit(noResult: true);
  }

  Future<void> removeItemFromAlbum(String albumId, String mediaId) async {
    final db = await database;
    await db.delete(
      'album_items',
      where: 'album_id = ? AND media_id = ?',
      whereArgs: [albumId, mediaId],
    );
  }

  // ---- Favorites ----

  Future<void> addFavorite(String id) async {
    final db = await database;
    await db.insert('favorites', {
      'media_id': id,
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
  }

  Future<void> removeFavorite(String id) async {
    final db = await database;
    await db.delete('favorites', where: 'media_id = ?', whereArgs: [id]);
  }

  Future<List<String>> getFavorites() async {
    final db = await database;
    final rows = await db.query('favorites');
    return rows.map((r) => r['media_id'] as String).toList();
  }

  // ---- Hidden ----

  Future<void> addHidden(String id) async {
    final db = await database;
    await db.insert('hidden', {
      'media_id': id,
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
  }

  Future<void> removeHidden(String id) async {
    final db = await database;
    await db.delete('hidden', where: 'media_id = ?', whereArgs: [id]);
  }

  Future<Set<String>> getHidden() async {
    final db = await database;
    final rows = await db.query('hidden');
    return rows.map((r) => r['media_id'] as String).toSet();
  }
}
