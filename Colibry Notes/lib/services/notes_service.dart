import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../models/folder.dart';
import '../models/note.dart';
import 'notes_database.dart';
import 'settings_service.dart';

List<Note> _parseNotesInIsolate(List<Map<String, dynamic>> maps) {
  final notes = <Note>[];
  for (final m in maps) {
    try {
      final note = Note.fromMap(m);
      if (noteAttachmentsFitStorage(note)) notes.add(note);
    } catch (e) {
      debugPrint('Skipping corrupted note: $e');
    }
  }
  return notes;
}

List<Folder> _parseFoldersInIsolate(List<Map<String, dynamic>> maps) {
  final folders = <Folder>[];
  for (final m in maps) {
    try {
      folders.add(Folder.fromMap(m));
    } catch (e) {
      debugPrint('Skipping corrupted folder: $e');
    }
  }
  return folders;
}

class NotesService {
  final SettingsService _settingsService;
  Future<void> _writeTail = Future<void>.value();

  NotesService(this._settingsService);

  Future<List<Note>> loadNotes() async {
    final db = NotesDatabase.instance;
    var notes = await db.getAllNotes();
    if (notes.isEmpty) {
      final legacy = await _settingsService.getNotes();
      if (legacy.isNotEmpty) {
        notes = _parseNotesInIsolate(legacy);
        await _enqueueWrite(() => db.replaceAllNotes(notes));
        await _settingsService.clearNotes();
      }
    }
    return notes;
  }

  Future<void> saveNotes(List<Note> notes) async {
    final snapshot = notes.map((note) => Note.fromMap(note.toMap())).toList();
    if (snapshot.any((note) => !noteAttachmentsFitStorage(note))) {
      throw StateError('One or more notes exceed attachment storage limits');
    }
    await _enqueueWrite(() => NotesDatabase.instance.replaceAllNotes(snapshot));
  }

  /// Upsert a single note — the hot path for autosave so only one row is
  /// written instead of re-serializing the whole corpus.
  Future<void> saveNote(Note note) async {
    final snapshot = Note.fromMap(note.toMap());
    if (!noteAttachmentsFitStorage(snapshot)) {
      throw StateError('Note attachments exceed storage limits');
    }
    await _enqueueWrite(() => NotesDatabase.instance.upsertNote(snapshot));
  }

  Future<List<Folder>> loadFolders() async {
    final db = NotesDatabase.instance;
    var folders = await db.getAllFolders();
    if (folders.isEmpty) {
      final legacy = await _settingsService.getFolders();
      if (legacy.isNotEmpty) {
        folders = _parseFoldersInIsolate(legacy);
        await _enqueueWrite(() => db.replaceAllFolders(folders));
        await _settingsService.clearFolders();
      }
    }
    return folders;
  }

  Future<void> saveFolders(List<Folder> folders) async {
    final snapshot = folders
        .map((folder) => Folder.fromMap(folder.toMap()))
        .toList();
    await _enqueueWrite(
      () => NotesDatabase.instance.replaceAllFolders(snapshot),
    );
  }

  Future<void> deleteFoldersAndReassignNotes(Iterable<String> folderIds) async {
    final ids = folderIds.toSet();
    await _enqueueWrite(
      () => NotesDatabase.instance.deleteFoldersAndReassignNotes(ids),
    );
  }

  Future<String> exportBackup() async {
    await _writeTail;
    final db = NotesDatabase.instance;
    final notes = (await db.getAllNotes()).map((n) => n.toMap()).toList();
    final folders = (await db.getAllFolders()).map((f) => f.toMap()).toList();
    final labels = await _settingsService.getLabels();
    final backup = {
      'version': 1,
      'notes': notes,
      'folders': folders,
      'labels': labels,
      'exportedAt': DateTime.now().toIso8601String(),
    };
    return json.encode(backup);
  }

  Future<bool> importBackup(String jsonStr) async {
    if (jsonStr.length > 50 * 1024 * 1024) return false;
    try {
      final decoded = json.decode(jsonStr);
      if (decoded is! Map) return false;
      final data = Map<String, dynamic>.from(decoded);
      if (data['version'] != null && data['version'] != 1) return false;

      List<Note>? notes;
      if (data.containsKey('notes')) {
        notes = _parseNotesStrict(data['notes']);
        if (notes == null) return false;
      }
      List<Folder>? folders;
      if (data.containsKey('folders')) {
        folders = _parseFoldersStrict(data['folders']);
        if (folders == null || !_validFolderGraph(folders)) return false;
      }
      if (notes != null && folders != null) {
        final folderIds = folders.map((folder) => folder.id).toSet();
        if (notes.any(
          (note) =>
              note.folderId.isNotEmpty && !folderIds.contains(note.folderId),
        )) {
          return false;
        }
      }
      List<String>? labels;
      if (data.containsKey('labels')) {
        final rawLabels = data['labels'];
        if (rawLabels is! List ||
            rawLabels.length > 1000 ||
            rawLabels.any((label) => label is! String || label.length > 256)) {
          return false;
        }
        labels = rawLabels.cast<String>();
      }

      await _enqueueWrite(() async {
        final db = NotesDatabase.instance;
        final previousNotes = await db.getAllNotes();
        final previousFolders = await db.getAllFolders();
        final previousLabels = await _settingsService.getLabels();
        try {
          await db.replaceAllData(
            notes ?? previousNotes,
            folders ?? previousFolders,
          );
          if (labels != null) await _settingsService.saveLabels(labels);
        } catch (_) {
          try {
            await db.replaceAllData(previousNotes, previousFolders);
            await _settingsService.saveLabels(previousLabels);
          } catch (rollbackError) {
            debugPrint('Notes backup rollback failed: $rollbackError');
          }
          rethrow;
        }
      });
      return true;
    } catch (e) {
      debugPrint('Error importing backup: $e');
      return false;
    }
  }

  Future<void> _enqueueWrite(Future<void> Function() operation) async {
    final result = _writeTail.then((_) => operation());
    _writeTail = result.then<void>(
      (_) {},
      onError: (Object error, StackTrace stack) {
        debugPrint('NotesService write queue failed: $error\n$stack');
      },
    );
    await result;
  }

  List<Note>? _parseNotesStrict(dynamic raw) {
    if (raw is! List) return null;
    if (raw.length > 10000) return null;
    final notes = <Note>[];
    for (final entry in raw) {
      if (entry is! Map) return null;
      try {
        final note = Note.fromMap(Map<String, dynamic>.from(entry));
        if (!noteAttachmentsFitStorage(note)) return null;
        notes.add(note);
      } catch (_) {
        return null;
      }
    }
    return notes;
  }

  List<Folder>? _parseFoldersStrict(dynamic raw) {
    if (raw is! List) return null;
    if (raw.length > 5000) return null;
    final folders = <Folder>[];
    final ids = <String>{};
    for (final entry in raw) {
      if (entry is! Map) return null;
      try {
        final folder = Folder.fromMap(Map<String, dynamic>.from(entry));
        if (folder.id.isEmpty || !ids.add(folder.id)) return null;
        folders.add(folder);
      } catch (_) {
        return null;
      }
    }
    return folders;
  }

  bool _validFolderGraph(List<Folder> folders) {
    final byId = {for (final folder in folders) folder.id: folder};
    for (final folder in folders) {
      final seen = <String>{};
      var current = folder;
      while (current.parentId.isNotEmpty) {
        if (!seen.add(current.id)) return false;
        final parent = byId[current.parentId];
        if (parent == null) return false;
        current = parent;
      }
    }
    return true;
  }
}
