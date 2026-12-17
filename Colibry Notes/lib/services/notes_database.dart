import 'dart:convert';

import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart' as p;

import '../models/folder.dart';
import '../models/note.dart';

/// Local, embedded SQLite store for Notes. Each note/folder is a
/// row (keyed by id) holding its full JSON, so a single autosave only
/// upserts the affected rows instead of rewriting the entire corpus into
/// one shared_preferences JSON string. (Redis would be wrong here — it's a
/// networked server; SQLite is the correct embedded choice.)
class NotesDatabase {
  static final NotesDatabase instance = NotesDatabase._();
  static Database? _db;
  static Future<Database>? _opening;

  NotesDatabase._();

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
    final dbPath = p.join(dir, 'zenith_notes.db');
    return openDatabase(
      dbPath,
      version: 3,
      onCreate: (db, _) async {
        await db.execute(
          'CREATE TABLE notes(id TEXT PRIMARY KEY, updated_at TEXT, data TEXT)',
        );
        await db.execute(
          'CREATE TABLE folders(id TEXT PRIMARY KEY, data TEXT)',
        );
        await db.execute(
          'CREATE INDEX idx_notes_updated_at ON notes(updated_at)',
        );
      },
      onUpgrade: _onUpgrade,
      onOpen: _ensureSchema,
    );
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    await _ensureSchema(db);
  }

  Future<void> _ensureSchema(Database db) async {
    await db.execute(
      'CREATE TABLE IF NOT EXISTS notes(id TEXT PRIMARY KEY, updated_at TEXT, data TEXT)',
    );
    await db.execute(
      'CREATE TABLE IF NOT EXISTS folders(id TEXT PRIMARY KEY, data TEXT)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_notes_updated_at ON notes(updated_at)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_notes_folder ON notes(data)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_folders_parent ON folders(data)',
    );
  }

  // ---- Notes ----

  Future<void> replaceAllNotes(List<Note> notes) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('notes');
      for (final n in notes) {
        await txn.insert('notes', {
          'id': n.id,
          'updated_at': n.updatedAt.toIso8601String(),
          'data': jsonEncode(n.toMap()),
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
    });
  }

  Future<void> replaceAllData(List<Note> notes, List<Folder> folders) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('notes');
      await txn.delete('folders');
      for (final note in notes) {
        await txn.insert('notes', {
          'id': note.id,
          'updated_at': note.updatedAt.toIso8601String(),
          'data': jsonEncode(note.toMap()),
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      for (final folder in folders) {
        await txn.insert('folders', {
          'id': folder.id,
          'data': jsonEncode(folder.toMap()),
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
    });
  }

  Future<void> upsertNote(Note note) async {
    final db = await database;
    await db.insert('notes', {
      'id': note.id,
      'updated_at': note.updatedAt.toIso8601String(),
      'data': jsonEncode(note.toMap()),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> deleteNote(String id) async {
    final db = await database;
    await db.delete('notes', where: 'id = ?', whereArgs: [id]);
  }

  Future<List<Note>> getAllNotes() async {
    final db = await database;
    final rows = await db.query('notes', orderBy: 'updated_at DESC');
    final notes = <Note>[];
    for (final row in rows) {
      try {
        final raw = row['data'] as String;
        if (raw.length > 64 * 1024 * 1024) continue;
        final data = jsonDecode(raw);
        if (data is Map) {
          final note = Note.fromMap(Map<String, dynamic>.from(data));
          if (!noteAttachmentsFitStorage(note)) note.attachments = [];
          notes.add(note);
        }
      } catch (_) {
        // One malformed row must not hide the rest of the user's notes.
      }
    }
    return notes;
  }

  // ---- Folders ----

  Future<void> replaceAllFolders(List<Folder> folders) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('folders');
      for (final f in folders) {
        await txn.insert('folders', {
          'id': f.id,
          'data': jsonEncode(f.toMap()),
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
    });
  }

  Future<void> upsertFolder(Folder folder) async {
    final db = await database;
    await db.insert('folders', {
      'id': folder.id,
      'data': jsonEncode(folder.toMap()),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> deleteFolder(String id) async {
    final db = await database;
    await db.delete('folders', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> deleteFoldersAndReassignNotes(Iterable<String> folderIds) async {
    final ids = folderIds.toSet().where((id) => id.isNotEmpty).toList();
    if (ids.isEmpty) return;
    final db = await database;
    final placeholders = List.filled(ids.length, '?').join(',');
    await db.transaction((txn) async {
      final rows = await txn.query('notes');
      for (final row in rows) {
        try {
          final data = jsonDecode(row['data'] as String);
          if (data is! Map || !ids.contains(data['folderId'])) continue;
          final updated = Map<String, dynamic>.from(data)..['folderId'] = '';
          await txn.update(
            'notes',
            {'updated_at': row['updated_at'], 'data': jsonEncode(updated)},
            where: 'id = ?',
            whereArgs: [row['id']],
          );
        } catch (_) {}
      }
      await txn.delete(
        'folders',
        where: 'id IN ($placeholders)',
        whereArgs: ids,
      );
    });
  }

  Future<List<Folder>> getAllFolders() async {
    final db = await database;
    final rows = await db.query('folders');
    final folders = <Folder>[];
    for (final row in rows) {
      try {
        final data = jsonDecode(row['data'] as String);
        if (data is Map) {
          folders.add(Folder.fromMap(Map<String, dynamic>.from(data)));
        }
      } catch (_) {}
    }
    return folders;
  }
}
