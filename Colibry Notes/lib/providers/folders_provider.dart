import 'package:flutter/foundation.dart';
import '../models/folder.dart';
import '../models/note.dart';
import '../services/notes_service.dart';

class FoldersProvider extends ChangeNotifier {
  final NotesService _notesService;
  final void Function(Set<String> folderIds)? _onFoldersDeleted;

  List<Folder> _allFolders = [];
  String _currentFolder = '';

  FoldersProvider(
    this._notesService, {
    void Function(Set<String> folderIds)? onFoldersDeleted,
  }) : _onFoldersDeleted = onFoldersDeleted;

  List<Folder> get allFolders => _allFolders;

  List<Folder> get rootFolders =>
      _allFolders.where((f) => f.parentId.isEmpty).toList();

  String get currentFolder => _currentFolder;

  Future<void> load() async {
    _allFolders = await _notesService.loadFolders();
    await _sanitizeFolderGraph();
    notifyListeners();
  }

  Future<void> _sanitizeFolderGraph() async {
    final unique = <Folder>[];
    final seenIds = <String>{};
    var changed = false;
    for (final folder in _allFolders) {
      final name = folder.name.trim();
      if (folder.id.isEmpty || name.isEmpty || !seenIds.add(folder.id)) {
        changed = true;
        continue;
      }
      if (name != folder.name) {
        folder.name = name;
        changed = true;
      }
      unique.add(folder);
    }
    if (unique.length != _allFolders.length) _allFolders = unique;
    final ids = _allFolders.map((folder) => folder.id).toSet();
    for (var i = 0; i < _allFolders.length; i++) {
      final folder = _allFolders[i];
      if (folder.parentId.isNotEmpty &&
          (folder.parentId == folder.id ||
              !ids.contains(folder.parentId) ||
              _wouldCreateCycle(folder.id, folder.parentId))) {
        _allFolders[i] = folder.copyWith(parentId: '');
        changed = true;
      }
    }
    if (changed) {
      // Repair malformed imported data before the next user mutation.
      await _notesService.saveFolders(_allFolders);
    }
  }

  Future<void> _persist() async {
    await _notesService.saveFolders(_allFolders);
    notifyListeners();
  }

  Future<void> createFolder(Folder folder) async {
    final name = folder.name.trim();
    if (folder.id.isEmpty ||
        name.isEmpty ||
        _allFolders.any((existing) => existing.id == folder.id) ||
        (folder.parentId.isNotEmpty &&
            (!_allFolders.any((existing) => existing.id == folder.parentId) ||
                _wouldCreateCycle(folder.id, folder.parentId)))) {
      return;
    }
    folder.name = name;
    _allFolders.add(folder);
    await _persist();
  }

  Future<void> renameFolder(String id, String newName) async {
    final idx = _allFolders.indexWhere((f) => f.id == id);
    if (idx != -1) {
      final trimmed = newName.trim();
      if (trimmed.isEmpty) return;
      _allFolders[idx] = _allFolders[idx].copyWith(name: trimmed);
      await _persist();
    }
  }

  Future<void> deleteFolder(String id) async {
    if (!_allFolders.any((folder) => folder.id == id)) return;
    final idsToDelete = <String>{id};
    var changed = true;
    while (changed) {
      changed = false;
      for (final folder in _allFolders) {
        if (idsToDelete.contains(folder.parentId) &&
            idsToDelete.add(folder.id)) {
          changed = true;
        }
      }
    }

    await _notesService.deleteFoldersAndReassignNotes(idsToDelete);
    _allFolders.removeWhere((f) => idsToDelete.contains(f.id));
    if (idsToDelete.contains(_currentFolder)) {
      _currentFolder = '';
    }
    _onFoldersDeleted?.call(idsToDelete);
    await _persist();
  }

  Future<bool> moveFolder(String id, String newParentId) async {
    final idx = _allFolders.indexWhere((f) => f.id == id);
    if (idx == -1 ||
        (newParentId.isNotEmpty &&
            (!_allFolders.any((folder) => folder.id == newParentId) ||
                _wouldCreateCycle(id, newParentId)))) {
      return false;
    }
    _allFolders[idx] = _allFolders[idx].copyWith(parentId: newParentId);
    await _persist();
    return true;
  }

  bool _wouldCreateCycle(String id, String newParentId) {
    var current = newParentId;
    final visited = <String>{};
    while (current.isNotEmpty && visited.add(current)) {
      if (current == id) return true;
      final parent = getFolder(current);
      if (parent == null) return false;
      current = parent.parentId;
    }
    return current.isNotEmpty;
  }

  Future<void> updateFolderColor(String id, String color) async {
    final idx = _allFolders.indexWhere((f) => f.id == id);
    if (idx != -1) {
      _allFolders[idx] = _allFolders[idx].copyWith(color: color);
      await _persist();
    }
  }

  Future<void> updateFolderIcon(String id, String icon) async {
    final idx = _allFolders.indexWhere((f) => f.id == id);
    if (idx != -1) {
      _allFolders[idx] = _allFolders[idx].copyWith(icon: icon);
      await _persist();
    }
  }

  void setCurrentFolder(String folderId) {
    _currentFolder = folderId;
    notifyListeners();
  }

  List<Note> getFolderNotes(List<Note> allNotes, String folderId) {
    return allNotes
        .where((n) => n.folderId == folderId && !n.isTrashed)
        .toList();
  }

  int getNoteCount(String folderId, List<Note> allNotes) {
    return allNotes
        .where((n) => n.folderId == folderId && !n.isTrashed && !n.isArchived)
        .length;
  }

  Folder? getFolder(String id) {
    try {
      return _allFolders.firstWhere((f) => f.id == id);
    } catch (_) {
      return null;
    }
  }
}
