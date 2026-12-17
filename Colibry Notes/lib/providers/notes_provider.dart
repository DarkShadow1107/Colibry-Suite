import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/note.dart';
import '../services/notes_service.dart';
import '../services/reminder_service.dart';
import '../services/settings_service.dart';
import '../services/export_service.dart';

enum ViewMode { list, grid }

enum SortMode { dateModified, dateCreated, title }

class NotesProvider extends ChangeNotifier {
  final NotesService _notesService;
  final SettingsService _settingsService;

  List<Note> _allNotes = [];
  String _currentFolder = '';
  String _searchQuery = '';
  String _activeLabelFilter = '';
  ViewMode _viewMode = ViewMode.list;
  SortMode _sortMode = SortMode.dateModified;
  bool _sortAscending = false;
  final Set<String> _selectedNotes = {};
  // First-class label set, persisted independently of notes so a label can
  // exist before being attached to anything (and survives becoming empty).
  Set<String> _labels = {};
  int _pageSize = 50;
  int _currentPage = 0;
  bool _hasMore = true;

  int _autoSaveInterval = 5;
  bool _autoSaveEnabled = true;
  int _defaultWordGoal = 0;

  bool _isLoading = false;

  // Cached filtered list so the home screen doesn't rebuild the entire
  // filter/sort pipeline on every frame.
  List<Note>? _filteredNotesCache;
  bool _filteredNotesDirty = true;

  NotesProvider(this._notesService, this._settingsService);

  SettingsService get settingsService => _settingsService;

  void _invalidateFilteredCache() {
    _filteredNotesDirty = true;
  }

  List<Note> get allNotes => _allNotes;
  bool get isMultiSelecting => _selectedNotes.isNotEmpty;
  Set<String> get selectedNotes => _selectedNotes;
  String get activeLabelFilter => _activeLabelFilter;
  bool get isLoading => _isLoading;
  int get pageSize => _pageSize;
  int get currentPage => _currentPage;
  bool get hasMore => _hasMore;
  int get autoSaveInterval => _autoSaveInterval;
  bool get autoSaveEnabled => _autoSaveEnabled;
  int get defaultWordGoal => _defaultWordGoal;

  List<String> get allLabels {
    final labels = <String>{..._labels};
    for (final n in _allNotes) {
      labels.addAll(n.labels);
    }
    final sorted = labels.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return sorted;
  }

  Map<String, int> get labelCounts {
    final counts = <String, int>{};
    for (final l in _labels) {
      counts[l] = counts[l] ?? 0;
    }
    for (final n in _allNotes) {
      if (n.isTrashed) continue;
      for (final l in n.labels) {
        counts[l] = (counts[l] ?? 0) + 1;
      }
    }
    return counts;
  }

  /// Adds a standalone label (no longer requires attaching it to a dummy note).
  Future<void> addLabel(String label) async {
    final trimmed = label.trim();
    if (trimmed.isEmpty || _labels.contains(trimmed)) return;
    _labels.add(trimmed);
    await _persistLabels();
    notifyListeners();
  }

  /// Removes a label entirely (from the set and from every note).
  Future<void> removeLabel(String label) async {
    _labels.remove(label);
    for (final n in _allNotes) {
      if (n.labels.contains(label)) {
        n.labels = n.labels.where((l) => l != label).toList();
      }
    }
    await _notesService.saveNotes(_allNotes);
    await _persistLabels();
    if (_activeLabelFilter == label) _activeLabelFilter = '';
    _invalidateFilteredCache();
    notifyListeners();
  }

  Future<void> _persistLabels() async {
    try {
      await _settingsService.saveLabels(_labels.toList());
    } catch (e) {
      debugPrint('Error saving labels: $e');
    }
  }

  List<Note> get filteredNotes {
    if (_filteredNotesCache != null && !_filteredNotesDirty) {
      return _filteredNotesCache!;
    }

    var notes = _allNotes.where((n) => !n.isTrashed && !n.isArchived).toList();

    if (_currentFolder.isNotEmpty) {
      notes = notes.where((n) => n.folderId == _currentFolder).toList();
    }

    if (_activeLabelFilter.isNotEmpty) {
      notes = notes
          .where((n) => n.labels.contains(_activeLabelFilter))
          .toList();
    }

    if (_searchQuery.isNotEmpty) {
      final q = _searchQuery.toLowerCase();
      notes = notes
          .where(
            (n) =>
                n.title.toLowerCase().contains(q) ||
                n.content.toLowerCase().contains(q) ||
                n.labels.any((l) => l.toLowerCase().contains(q)),
          )
          .toList();
    }

    notes.sort((a, b) {
      int cmp;
      switch (_sortMode) {
        case SortMode.dateModified:
          cmp = a.updatedAt.compareTo(b.updatedAt);
          break;
        case SortMode.dateCreated:
          cmp = a.createdAt.compareTo(b.createdAt);
          break;
        case SortMode.title:
          cmp = a.title.toLowerCase().compareTo(b.title.toLowerCase());
          break;
      }
      if (a.isPinned != b.isPinned) {
        return a.isPinned ? -1 : 1;
      }
      return _sortAscending ? cmp : -cmp;
    });

    _filteredNotesCache = notes;
    _filteredNotesDirty = false;
    return notes;
  }

  List<Note> get pinnedNotes => filteredNotes.where((n) => n.isPinned).toList();
  List<Note> get unpinnedNotes =>
      filteredNotes.where((n) => !n.isPinned).toList();
  List<Note> get trashNotes => _allNotes.where((n) => n.isTrashed).toList();
  List<Note> get archivedNotes =>
      _allNotes.where((n) => n.isArchived && !n.isTrashed).toList();

  String get currentFolder => _currentFolder;
  String get searchQuery => _searchQuery;
  ViewMode get viewMode => _viewMode;
  SortMode get sortMode => _sortMode;
  bool get sortAscending => _sortAscending;

  Future<void> load() async {
    if (_isLoading) return;
    _isLoading = true;
    notifyListeners();
    try {
      final results = await Future.wait([
        _notesService.loadNotes(),
        _settingsService.getViewMode(),
        _settingsService.getSortMode(),
        _settingsService.getSortAscending(),
        _settingsService.getAutoSaveInterval(),
        _settingsService.getAutoSaveEnabled(),
        _settingsService.getPageSize(),
        _settingsService.getDefaultWordGoal(),
        _settingsService.getLabels(),
      ]);
      _allNotes = results[0] as List<Note>;
      final vm = results[1] as String;
      _viewMode = vm == 'grid' ? ViewMode.grid : ViewMode.list;
      final sm = results[2] as String;
      _sortMode = SortMode.values.firstWhere(
        (e) => e.name == sm,
        orElse: () => SortMode.dateModified,
      );
      _sortAscending = results[3] as bool;
      _autoSaveInterval = results[4] as int;
      _autoSaveEnabled = results[5] as bool;
      _pageSize = results[6] as int;
      _defaultWordGoal = results[7] as int;
      _labels = (results[8] as List<String>).toSet();
      _currentPage = 0;
      _invalidateFilteredCache();
      _hasMore = filteredNotes.length > _pageSize;

      for (final n in _allNotes) {
        if (n.reminderAt != null && !n.isTrashed && !n.isArchived) {
          ReminderService.schedule(n);
        }
      }
    } catch (e) {
      debugPrint('Error loading notes: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void loadMore() {
    if (!_hasMore) return;
    final total = filteredNotes.length;
    if ((_currentPage + 1) * _pageSize < total) {
      _currentPage += 1;
      notifyListeners();
    } else {
      _hasMore = false;
      notifyListeners();
    }
  }

  void resetPagination() {
    _invalidateFilteredCache();
    _currentPage = 0;
    _hasMore = filteredNotes.length > _pageSize;
    notifyListeners();
  }

  List<Note> pagedNotes() {
    final all = filteredNotes;
    if (all.length <= _pageSize) return all;
    return all.take((_currentPage + 1) * _pageSize).toList();
  }

  Note? getNote(String id) {
    try {
      return _allNotes.firstWhere((n) => n.id == id);
    } catch (_) {
      return null;
    }
  }

  /// Keeps the in-memory view consistent with a transactional folder delete.
  /// The database operation has already reassigned these rows to the root.
  void reassignNotesFromFolders(Set<String> folderIds) {
    var changed = false;
    for (final note in _allNotes) {
      if (folderIds.contains(note.folderId)) {
        note.folderId = '';
        changed = true;
      }
    }
    if (changed) {
      _invalidateFilteredCache();
      notifyListeners();
    }
  }

  Future<void> clearMissingFolderReferences(Set<String> validFolderIds) async {
    final invalid = <String>{};
    for (final note in _allNotes) {
      if (note.folderId.isNotEmpty && !validFolderIds.contains(note.folderId)) {
        invalid.add(note.folderId);
      }
    }
    if (invalid.isEmpty) return;
    reassignNotesFromFolders(invalid);
    await _notesService.saveNotes(_allNotes);
  }

  Future<void> addNote(Note note) async {
    _invalidateFilteredCache();
    _allNotes.add(note);
    resetPagination();
    await _notesService.saveNotes(_allNotes);
    if (note.reminderAt != null) {
      await ReminderService.schedule(note);
    }
    notifyListeners();
  }

  Future<void> createNote(Note note) async {
    _invalidateFilteredCache();
    final index = _allNotes.indexWhere((n) => n.id == note.id);
    if (index != -1) {
      _allNotes[index] = note;
    } else {
      _allNotes.add(note);
    }
    resetPagination();
    await _notesService.saveNote(note);
    if (note.reminderAt != null) {
      await ReminderService.schedule(note);
    } else {
      await ReminderService.cancel(note.id);
    }
    notifyListeners();
  }

  Future<void> updateNote(Note note) async {
    _invalidateFilteredCache();
    final index = _allNotes.indexWhere((n) => n.id == note.id);
    if (index != -1) {
      _allNotes[index] = note;
      await _notesService.saveNote(note);
      if (note.reminderAt != null && !note.isTrashed && !note.isArchived) {
        await ReminderService.schedule(note);
      } else {
        await ReminderService.cancel(note.id);
      }
      notifyListeners();
    }
  }

  Future<void> deleteNote(String id) async {
    _invalidateFilteredCache();
    final index = _allNotes.indexWhere((n) => n.id == id);
    if (index != -1) {
      _allNotes[index].isTrashed = true;
      _allNotes[index].deletedAt = DateTime.now();
      await ReminderService.cancel(id);
      await _notesService.saveNotes(_allNotes);
      resetPagination();
      notifyListeners();
    }
  }

  Future<void> restoreNote(String id) async {
    _invalidateFilteredCache();
    final index = _allNotes.indexWhere((n) => n.id == id);
    if (index != -1) {
      _allNotes[index].isTrashed = false;
      _allNotes[index].deletedAt = null;
      await _notesService.saveNotes(_allNotes);
      if (_allNotes[index].reminderAt != null) {
        await ReminderService.schedule(_allNotes[index]);
      }
      resetPagination();
      notifyListeners();
    }
  }

  Future<void> permanentDelete(String id) async {
    _invalidateFilteredCache();
    _allNotes.removeWhere((n) => n.id == id);
    await ReminderService.cancel(id);
    await _notesService.saveNotes(_allNotes);
    resetPagination();
    notifyListeners();
  }

  Future<void> togglePin(String id) async {
    _invalidateFilteredCache();
    final index = _allNotes.indexWhere((n) => n.id == id);
    if (index != -1) {
      _allNotes[index].isPinned = !_allNotes[index].isPinned;
      await _notesService.saveNotes(_allNotes);
      notifyListeners();
    }
  }

  Future<void> toggleArchive(String id) async {
    _invalidateFilteredCache();
    final index = _allNotes.indexWhere((n) => n.id == id);
    if (index != -1) {
      _allNotes[index].isArchived = !_allNotes[index].isArchived;
      if (_allNotes[index].isArchived) {
        await ReminderService.cancel(id);
      } else if (_allNotes[index].reminderAt != null) {
        await ReminderService.schedule(_allNotes[index]);
      }
      await _notesService.saveNotes(_allNotes);
      resetPagination();
      notifyListeners();
    }
  }

  Future<void> toggleChecklistItem(String noteId, String itemId) async {
    _invalidateFilteredCache();
    final index = _allNotes.indexWhere((n) => n.id == noteId);
    if (index != -1) {
      final itemIndex = _allNotes[index].checklistItems.indexWhere(
        (i) => i.id == itemId,
      );
      if (itemIndex != -1) {
        _allNotes[index].checklistItems[itemIndex].isDone =
            !_allNotes[index].checklistItems[itemIndex].isDone;
        _allNotes[index].updatedAt = DateTime.now();
        await _notesService.saveNotes(_allNotes);
        notifyListeners();
      }
    }
  }

  Future<void> removeChecklistItem(String noteId, String itemId) async {
    _invalidateFilteredCache();
    final index = _allNotes.indexWhere((n) => n.id == noteId);
    if (index != -1) {
      _allNotes[index].checklistItems.removeWhere((i) => i.id == itemId);
      _allNotes[index].updatedAt = DateTime.now();
      await _notesService.saveNotes(_allNotes);
      notifyListeners();
    }
  }

  Future<void> addChecklistItem(String noteId, String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty || trimmed.length > 4096) return;
    _invalidateFilteredCache();
    final index = _allNotes.indexWhere((n) => n.id == noteId);
    if (index != -1) {
      if (_allNotes[index].checklistItems.length >= 1000) return;
      _allNotes[index].checklistItems.add(ChecklistItem(text: trimmed));
      _allNotes[index].updatedAt = DateTime.now();
      await _notesService.saveNotes(_allNotes);
      notifyListeners();
    }
  }

  Future<void> duplicateNote(String id) async {
    _invalidateFilteredCache();
    final index = _allNotes.indexWhere((n) => n.id == id);
    if (index != -1) {
      final original = _allNotes[index];
      final copy = original.duplicate();
      _allNotes.add(copy);
      await _notesService.saveNotes(_allNotes);
      resetPagination();
      notifyListeners();
    }
  }

  Future<ExportResult> exportNoteToFile(String id, ExportFormat format) async {
    final note = getNote(id);
    if (note == null) {
      return ExportResult.failure('Note not found');
    }
    return ExportService.export(note, format);
  }

  Future<ExportResult> shareNote(String id, ExportFormat format) async {
    final note = getNote(id);
    if (note == null) {
      return ExportResult.failure('Note not found');
    }
    return ExportService.share(note, format);
  }

  Future<ExportResult> saveNoteWithPicker(
    String id,
    ExportFormat format,
  ) async {
    final note = getNote(id);
    if (note == null) {
      return ExportResult.failure('Note not found');
    }
    return ExportService.saveWithPicker(note, format);
  }

  Future<void> setNoteLabels(String noteId, List<String> labels) async {
    _invalidateFilteredCache();
    final index = _allNotes.indexWhere((n) => n.id == noteId);
    if (index != -1) {
      _allNotes[index].labels = labels;
      _allNotes[index].updatedAt = DateTime.now();
      await _notesService.saveNotes(_allNotes);
      var changed = false;
      for (final l in labels) {
        if (l.isNotEmpty && !_labels.contains(l)) {
          _labels.add(l);
          changed = true;
        }
      }
      if (changed) await _persistLabels();
      notifyListeners();
    }
  }

  Future<void> addAttachment(String noteId, NoteAttachment attachment) async {
    _invalidateFilteredCache();
    final index = _allNotes.indexWhere((n) => n.id == noteId);
    if (index != -1) {
      final note = _allNotes[index];
      if (note.attachments.length >= NoteStorageLimits.maxAttachmentsPerNote) {
        return;
      }
      final next = List<NoteAttachment>.from(note.attachments)..add(attachment);
      final candidate = note.copyWith(attachments: next);
      if (!noteAttachmentsFitStorage(candidate)) return;
      note.attachments.add(attachment);
      _allNotes[index].updatedAt = DateTime.now();
      await _notesService.saveNotes(_allNotes);
      notifyListeners();
    }
  }

  Future<void> removeAttachment(String noteId, String attachmentId) async {
    _invalidateFilteredCache();
    final index = _allNotes.indexWhere((n) => n.id == noteId);
    if (index != -1) {
      _allNotes[index].attachments.removeWhere((a) => a.id == attachmentId);
      _allNotes[index].updatedAt = DateTime.now();
      await _notesService.saveNotes(_allNotes);
      notifyListeners();
    }
  }

  Future<void> setReminder(
    String noteId,
    DateTime? when,
    RecurringInterval recurring,
  ) async {
    _invalidateFilteredCache();
    final index = _allNotes.indexWhere((n) => n.id == noteId);
    if (index != -1) {
      _allNotes[index].reminderAt = when;
      _allNotes[index].recurring = recurring;
      _allNotes[index].reminderFired = false;
      _allNotes[index].updatedAt = DateTime.now();
      await _notesService.saveNotes(_allNotes);
      if (when != null) {
        await ReminderService.schedule(_allNotes[index]);
      } else {
        await ReminderService.cancel(noteId);
      }
      notifyListeners();
    }
  }

  Future<void> setWordGoal(String noteId, int? goal) async {
    _invalidateFilteredCache();
    final index = _allNotes.indexWhere((n) => n.id == noteId);
    if (index != -1) {
      _allNotes[index].wordGoal = goal;
      await _notesService.saveNotes(_allNotes);
      notifyListeners();
    }
  }

  int findInNote(Note note, String query, {bool caseSensitive = false}) {
    if (query.isEmpty) return 0;
    final text = '${note.title}\n${note.content}';
    if (caseSensitive) {
      return text.split(query).length - 1;
    }
    return text.toLowerCase().split(query.toLowerCase()).length - 1;
  }

  int replaceInNote(
    Note note,
    String find,
    String replace, {
    bool caseSensitive = false,
  }) {
    if (find.isEmpty) return 0;
    var count = 0;
    final origTitle = note.title;
    final origContent = note.content;
    if (caseSensitive) {
      count += find.allMatches(note.title).length;
      count += find.allMatches(note.content).length;
      note.title = note.title.replaceAll(find, replace);
      note.content = note.content.replaceAll(find, replace);
    } else {
      final pattern = RegExp(RegExp.escape(find), caseSensitive: false);
      final titleMatches = pattern.allMatches(note.title).length;
      final contentMatches = pattern.allMatches(note.content).length;
      count = titleMatches + contentMatches;
      note.title = note.title.replaceAllMapped(pattern, (_) => replace);
      note.content = note.content.replaceAllMapped(pattern, (_) => replace);
    }
    if (note.title != origTitle || note.content != origContent) {
      note.updatedAt = DateTime.now();
    }
    return count;
  }

  void toggleSelectNote(String id) {
    if (_selectedNotes.contains(id)) {
      _selectedNotes.remove(id);
    } else {
      _selectedNotes.add(id);
    }
    notifyListeners();
  }

  void clearSelection() {
    _selectedNotes.clear();
    notifyListeners();
  }

  void selectAll() {
    for (final n in filteredNotes) {
      _selectedNotes.add(n.id);
    }
    notifyListeners();
  }

  Future<void> bulkPin() async {
    _invalidateFilteredCache();
    for (final id in _selectedNotes) {
      final index = _allNotes.indexWhere((n) => n.id == id);
      if (index != -1) {
        _allNotes[index].isPinned = true;
      }
    }
    _selectedNotes.clear();
    await _notesService.saveNotes(_allNotes);
    notifyListeners();
  }

  Future<void> bulkArchive() async {
    _invalidateFilteredCache();
    for (final id in _selectedNotes) {
      final index = _allNotes.indexWhere((n) => n.id == id);
      if (index != -1) {
        _allNotes[index].isArchived = true;
        await ReminderService.cancel(id);
      }
    }
    _selectedNotes.clear();
    await _notesService.saveNotes(_allNotes);
    resetPagination();
    notifyListeners();
  }

  Future<void> bulkDelete() async {
    _invalidateFilteredCache();
    for (final id in _selectedNotes) {
      final index = _allNotes.indexWhere((n) => n.id == id);
      if (index != -1) {
        _allNotes[index].isTrashed = true;
        _allNotes[index].deletedAt = DateTime.now();
        await ReminderService.cancel(id);
      }
    }
    _selectedNotes.clear();
    await _notesService.saveNotes(_allNotes);
    resetPagination();
    notifyListeners();
  }

  void searchNotes(String query) {
    _searchQuery = query;
    resetPagination();
  }

  void setLabelFilter(String label) {
    _activeLabelFilter = label;
    resetPagination();
  }

  void setFolder(String folderId) {
    _currentFolder = folderId;
    resetPagination();
  }

  void search(String query) {
    _searchQuery = query;
    resetPagination();
  }

  Future<void> setViewMode(ViewMode mode) async {
    _viewMode = mode;
    await _settingsService.setViewMode(mode.name);
    notifyListeners();
  }

  Future<void> setSortMode(SortMode mode) async {
    _sortMode = mode;
    await _settingsService.setSortMode(mode.name);
    resetPagination();
  }

  Future<void> toggleSortAscending() async {
    _sortAscending = !_sortAscending;
    await _settingsService.setSortAscending(_sortAscending);
    resetPagination();
  }

  Future<void> emptyTrash() async {
    _invalidateFilteredCache();
    final toRemove = _allNotes
        .where((n) => n.isTrashed)
        .map((n) => n.id)
        .toList();
    for (final id in toRemove) {
      await ReminderService.cancel(id);
    }
    _allNotes.removeWhere((n) => n.isTrashed);
    await _notesService.saveNotes(_allNotes);
    notifyListeners();
  }

  Future<void> setAutoSaveEnabledLocal(bool enabled) async {
    _autoSaveEnabled = enabled;
    await _settingsService.setAutoSaveEnabled(enabled);
    notifyListeners();
  }

  Future<void> setAutoSaveIntervalLocal(int seconds) async {
    _autoSaveInterval = seconds;
    await _settingsService.setAutoSaveInterval(seconds);
    notifyListeners();
  }

  Future<void> setPageSizeLocal(int size) async {
    _pageSize = size;
    await _settingsService.setPageSize(size);
    resetPagination();
  }

  Future<void> setDefaultWordGoalLocal(int goal) async {
    _defaultWordGoal = goal;
    await _settingsService.setDefaultWordGoal(goal);
    notifyListeners();
  }
}
