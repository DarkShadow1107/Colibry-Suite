import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:mime/mime.dart' as mime_pkg;
import 'package:path/path.dart' as p;
import '../models/file_item.dart';
import '../models/network_location.dart';
import '../services/file_service.dart';
import '../services/network_ftp_session.dart';
import '../services/network_transfer.dart';
import '../services/settings_service.dart';
import '../services/storage_path.dart';
import '../services/trash_service.dart';

enum ViewMode { list, grid }

enum SortMode { name, date, size, type }

class FileCategoryFilter {
  final FileCategory category;
  final String label;

  const FileCategoryFilter(this.category, this.label);
}

class FileProvider extends ChangeNotifier {
  final SettingsService _settingsService;

  String _currentPath = '/storage/emulated/0';
  List<FileItem> _files = [];
  List<FileItem> _allFiles = [];
  String? _snapshotPath;
  ViewMode _viewMode = ViewMode.list;
  SortMode _sortMode = SortMode.name;
  bool _sortAscending = true;
  bool _showHidden = true;
  int _trashRetentionDays = TrashService.defaultRetentionDays;
  bool _isLoading = false;
  String? _lastError;
  String _searchQuery = '';
  List<FileItem>? _directoryFilesBeforeDeepSearch;
  String? _deepSearchPath;
  FileCategory? _categoryFilter;
  List<String> _favorites = [];
  final List<String> _navigationHistory = [];

  bool _selectionMode = false;
  final Set<String> _selectedPaths = {};
  List<String>? _clipboardPaths;
  bool _clipboardIsMove = false;
  bool _clipboardBusy = false;
  List<RemoteTransferItem>? _remoteClipboard;
  final List<String> _recentFiles = [];

  final Map<String, List<FileItem>> _cache = {};
  int _cachedItemCount = 0;
  static const int _maxCacheEntries = 32;
  Timer? _searchDebounce;
  int _operationId = 0;
  bool _disposed = false;
  FileOperationToken? _searchToken;
  final Map<String, FileOperationToken> _indexTokens = {};
  Future<void> _favoritesWriteQueue = Future<void>.value();
  Future<void> _recentWriteQueue = Future<void>.value();

  FileProvider(this._settingsService);

  String get currentPath => _currentPath;
  String? get parentPath {
    if (atStorageRoot(_currentPath)) return null;
    final parent = p.dirname(_currentPath);
    if (parent == _currentPath) return null;
    return parent;
  }

  List<FileItem> get files => _files;
  ViewMode get viewMode => _viewMode;
  SortMode get sortMode => _sortMode;
  bool get sortAscending => _sortAscending;
  bool get showHidden => _showHidden;
  int get trashRetentionDays => _trashRetentionDays;
  bool get isLoading => _isLoading;
  String? get lastError => _lastError == null ? null : storageMessage(_lastError!);
  String get searchQuery => _searchQuery;
  FileCategory? get categoryFilter => _categoryFilter;
  List<String> get favorites => _favorites;
  List<String> get navigationHistory => _navigationHistory;
  bool get isSelectionMode => _selectionMode;
  bool get hasClipboard => clipboardCount > 0;
  int get clipboardCount =>
      _remoteClipboard?.length ?? (_clipboardPaths?.length ?? 0);
  bool get clipboardIsMove => _clipboardIsMove;
  bool get clipboardBusy => _clipboardBusy;
  Set<String> get selectedPaths => _selectedPaths;
  int get selectedCount => _selectedPaths.length;
  List<String> get clipboardPaths => _clipboardPaths ?? [];
  List<String> get recentFiles => _recentFiles;

  Future<void> loadSettings() async {
    try {
      final viewModeInt = await _settingsService.getViewMode();
      _viewMode = viewModeInt == 0 ? ViewMode.list : ViewMode.grid;

      final sortModeInt = await _settingsService.getSortMode();
      _sortMode = SortMode.values[sortModeInt.clamp(0, 3).toInt()];

      _sortAscending = await _settingsService.getSortAscending();
      _showHidden = await _settingsService.getShowHidden();
      _trashRetentionDays = await _settingsService.getTrashRetentionDays();

      final savedPath = await _settingsService.getLastPath();
      _currentPath = const ['', '/', '/storage', '/storage/emulated'].contains(savedPath)
          ? await FileService.getInternalStoragePath()
          : savedPath;
      _favorites = await _settingsService.getFavorites();
      _recentFiles.addAll((await _settingsService.getRecentFiles()).take(50));
      notifyListeners();
    } catch (e) {
      debugPrint('Error loading settings: $e');
    }
  }

  Future<void> navigateTo(String path) async {
    if (_currentPath == path) return;
    _navigationHistory.add(_currentPath);
    _currentPath = path;
    _searchQuery = '';
    _lastError = null;
    _categoryFilter = null;
    _directoryFilesBeforeDeepSearch = null;
    _deepSearchPath = null;
    _searchDebounce?.cancel();
    _cancelIndexing();
    _selectionMode = false;
    _selectedPaths.clear();
    await _openPath(path);
  }

  Future<void> _openPath(String path) async {
    final loading = loadDirectory(path);
    try {
      await _settingsService.setLastPath(path);
    } catch (e) {
      debugPrint('Error saving current path: $e');
    }
    await loading;
  }

  Future<void> goBack() async {
    if (_searchQuery.isNotEmpty || _categoryFilter != null) {
      _searchDebounce?.cancel();
      _cancelIndexing();
      _operationId++;
      _isLoading = false;
      _searchToken = null;
      _restoreDirectoryAfterDeepSearch();
      _searchQuery = '';
      _categoryFilter = null;
      _applyFilters();
      notifyListeners();
      return;
    }
    if (_navigationHistory.isNotEmpty) {
      _currentPath = _navigationHistory.removeLast();
    } else {
      final parent = parentPath;
      if (parent == null) return;
      _currentPath = parent;
    }
    await _openPath(_currentPath);
  }

  Future<void> refresh({bool silent = false}) async {
    final path = _currentPath;
    final operationId = ++_operationId;
    if (!silent && _isCurrentOperation(operationId, path)) {
      _isLoading = true;
      notifyListeners();
    }

    await _refreshPath(path, operationId, silent: silent);
  }

  Future<void> _refreshPath(
    String path,
    int operationId, {
    required bool silent,
  }) async {
    try {
      final items = await FileService.listDirectory(
        path,
        showHidden: _showHidden,
        sort: false,
        isCancelled: () => !_isCurrentOperation(operationId, path),
      );
      if (!_isCurrentOperation(operationId, path)) return;
      _lastError = null;
      _allFiles = _withFavoriteState(items);
      _snapshotPath = path;
      _directoryFilesBeforeDeepSearch = null;
      _deepSearchPath = null;
      _putCache(path, _allFiles);
      unawaited(
        FileService.saveDirectoryCache(
          path,
          _allFiles,
          showHidden: _showHidden,
        ),
      );
      _applyFilters();
    } catch (e) {
      debugPrint('Error reading directory $path: $e');
      if (_isCurrentOperation(operationId, path)) {
        _lastError = 'Unable to read this folder. Check access and retry.';
        if (_snapshotPath != path) _allFiles = [];
        _applyFilters();
      }
    }

    if (_isCurrentOperation(operationId, path)) {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Loads a directory with a cache-first strategy.  If a persistent
  /// cache exists, show it instantly and refresh in the background.
  /// This is what gives the "10 ms" folder-open feel.
  Future<void> loadDirectory(String path) async {
    final operationId = ++_operationId;
    final showHidden = _showHidden;
    _lastError = null;
    final memory = _cache.remove(path);
    if (memory != null) {
      _cache[path] = memory;
      _allFiles = _withFavoriteState(memory);
      _snapshotPath = path;
      _applyFilters();
      _isLoading = false;
      notifyListeners();
      await _refreshPath(path, operationId, silent: true);
      return;
    }

    _isLoading = true;
    notifyListeners();
    final cached = await FileService.loadDirectoryCache(
      path,
      showHidden: showHidden,
    );
    if (!_isCurrentOperation(operationId, path)) return;
    if (cached != null) {
      _allFiles = _withFavoriteState(cached);
      _snapshotPath = path;
      _putCache(path, cached);
      _applyFilters();
      _isLoading = false;
      notifyListeners();
      await _refreshPath(path, operationId, silent: true);
      return;
    }

    await _refreshPath(path, operationId, silent: false);
  }

  bool _isCurrentOperation(int operationId, String path) =>
      operationId == _operationId && path == _currentPath;

  List<FileItem> _withFavoriteState(Iterable<FileItem> items) {
    final favorites = _favorites.toSet();
    return items
        .map((item) {
          final favorite = favorites.contains(item.path);
          return item.isFavorite == favorite
              ? item
              : item.copyWith(isFavorite: favorite);
        })
        .toList(growable: false);
  }

  void _putCache(String path, List<FileItem> items) {
    final existing = _cache.remove(path);
    if (existing != null) _cachedItemCount -= existing.length;
    const maxCachedItems = 12000;
    if (items.length > maxCachedItems) return;
    // Track the total once instead of re-summing every cached list per insert.
    while (_cache.isNotEmpty &&
        (_cache.length >= _maxCacheEntries ||
            _cachedItemCount + items.length > maxCachedItems)) {
      final oldestKey = _cache.keys.first;
      _cachedItemCount -= _cache.remove(oldestKey)!.length;
    }
    _cache[path] = List<FileItem>.from(items, growable: false);
    _cachedItemCount += items.length;
  }

  void invalidateCache([String? path]) {
    if (path != null) {
      final removed = _cache.remove(path);
      if (removed != null) _cachedItemCount -= removed.length;
    } else {
      _cache.clear();
      _cachedItemCount = 0;
    }
    invalidateCategoryCache();
  }

  void _sortFiles() {
    _files.sort((a, b) {
      if (a.isDirectory && !b.isDirectory) return -1;
      if (!a.isDirectory && b.isDirectory) return 1;

      int cmp;
      switch (_sortMode) {
        case SortMode.name:
          cmp = a.sortName.compareTo(b.sortName);
          break;
        case SortMode.date:
          cmp = a.modifiedDate.compareTo(b.modifiedDate);
          break;
        case SortMode.size:
          cmp = a.size.compareTo(b.size);
          break;
        case SortMode.type:
          cmp = a.extension.compareTo(b.extension);
          break;
      }
      // Stable, predictable order for equal keys (e.g. the same date).
      if (cmp == 0) {
        cmp = a.sortName.compareTo(b.sortName);
        if (cmp == 0) cmp = a.name.compareTo(b.name);
      }
      return _sortAscending ? cmp : -cmp;
    });
  }

  void _applyFilters() {
    final cat = _categoryFilter;
    final q = _searchQuery.toLowerCase();
    _files = cat == null && q.isEmpty
        ? List.of(_allFiles)
        : _allFiles
              .where(
                (f) =>
                    (cat == null ||
                        (!f.isDirectory && f.typeCategory == cat)) &&
                    (q.isEmpty || f.sortName.contains(q)),
              )
              .toList();
    _sortFiles();
  }

  void search(String query) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 200), () {
      final normalizedQuery = query.trim();
      if (normalizedQuery.isEmpty) _restoreDirectoryAfterDeepSearch();
      _searchQuery = normalizedQuery;
      _applyFilters();
      notifyListeners();
    });
  }

  void setCategoryFilter(FileCategory? category) {
    _categoryFilter = category;
    if (_cache.containsKey(_currentPath)) {
      _allFiles = _withFavoriteState(_cache[_currentPath]!);
    }
    _applyFilters();
    notifyListeners();
  }

  Future<void> setViewMode(ViewMode mode) async {
    _viewMode = mode;
    notifyListeners();
    await _settingsService.setViewMode(mode.index);
  }

  Future<void> setSortMode(SortMode mode) async {
    _sortMode = mode;
    _sortFiles();
    notifyListeners();
    await _settingsService.setSortMode(mode.index);
  }

  Future<void> setSortAscending(bool ascending) async {
    if (_sortAscending == ascending) return;
    _sortAscending = ascending;
    _sortFiles();
    notifyListeners();
    await _settingsService.setSortAscending(_sortAscending);
  }

  Future<void> toggleSortAscending() => setSortAscending(!_sortAscending);

  Future<void> toggleHidden() async {
    _showHidden = !_showHidden;
    try {
      await _settingsService.setShowHidden(_showHidden);
    } catch (e) {
      debugPrint('Error saving hidden-file setting: $e');
    }
    invalidateCache();
    invalidateCategoryCache();
    await refresh();
  }

  Future<void> toggleFavorite(String path) async {
    final bool isNowFavorite;
    if (_favorites.contains(path)) {
      _favorites.remove(path);
      isNowFavorite = false;
    } else {
      _favorites.add(path);
      isNowFavorite = true;
    }
    _updateFavoriteState(path, isNowFavorite);
    _queueFavoritesSave();
    notifyListeners();
  }

  Future<void> removeFavorite(String path) async {
    if (!_favorites.remove(path)) return;
    _updateFavoriteState(path, false);
    _queueFavoritesSave();
    notifyListeners();
  }

  void _updateFavoriteState(String path, bool isFavorite) {
    void update(List<FileItem> items) {
      for (final item in items) {
        if (item.path == path) item.isFavorite = isFavorite;
      }
    }

    update(_allFiles);
    update(_files);
    for (final cached in _cache.values) {
      update(cached);
    }
  }

  void _queueFavoritesSave() {
    final snapshot = List<String>.from(_favorites);
    _favoritesWriteQueue = _favoritesWriteQueue.then<void>((_) async {
      try {
        await _settingsService.saveFavorites(snapshot);
      } catch (e) {
        debugPrint('Error saving favorites: $e');
      }
    });
  }

  void _queueRecentSave() {
    final snapshot = List<String>.from(_recentFiles);
    _recentWriteQueue = _recentWriteQueue.then<void>((_) async {
      try {
        await _settingsService.setRecentFiles(snapshot);
      } catch (e) {
        debugPrint('Error saving recent files: $e');
      }
    });
  }

  bool _pathMatches(String path, String target) {
    final normalizedPath = _referencePath(path);
    final normalizedTarget = _referencePath(target);
    return normalizedPath == normalizedTarget ||
        normalizedPath.startsWith('$normalizedTarget/');
  }

  String _referencePath(String path) {
    final normalized = p.normalize(path).replaceAll('\\', '/');
    return Platform.isWindows ? normalized.toLowerCase() : normalized;
  }

  String _remapPath(String path, String oldPath, String newPath) {
    final normalizedPath = p.normalize(path).replaceAll('\\', '/');
    final normalizedOld = p.normalize(oldPath).replaceAll('\\', '/');
    final comparablePath = _referencePath(path);
    final comparableOld = _referencePath(oldPath);
    if (comparablePath == comparableOld) return newPath;
    if (!comparablePath.startsWith('$comparableOld/')) return path;
    return p.join(newPath, normalizedPath.substring(normalizedOld.length + 1));
  }

  void _removePathReferences(String path) {
    final favoriteCount = _favorites.length;
    _favorites.removeWhere((favorite) => _pathMatches(favorite, path));
    final favoritesChanged = _favorites.length != favoriteCount;
    final recentCount = _recentFiles.length;
    _recentFiles.removeWhere((recent) => _pathMatches(recent, path));
    _selectedPaths.removeWhere((selected) => _pathMatches(selected, path));
    _clipboardPaths?.removeWhere((clipboard) => _pathMatches(clipboard, path));
    if (_selectedPaths.isEmpty) _selectionMode = false;
    if (_clipboardPaths != null && _clipboardPaths!.isEmpty) {
      _clipboardPaths = null;
      _clipboardIsMove = false;
    }
    if (favoritesChanged) _queueFavoritesSave();
    if (_recentFiles.length != recentCount) _queueRecentSave();
  }

  void _replacePathReferences(String oldPath, String newPath) {
    var favoritesChanged = false;
    for (var index = 0; index < _favorites.length; index++) {
      final remapped = _remapPath(_favorites[index], oldPath, newPath);
      if (remapped != _favorites[index]) {
        _favorites[index] = remapped;
        favoritesChanged = true;
      }
    }
    for (var index = 0; index < _recentFiles.length; index++) {
      _recentFiles[index] = _remapPath(_recentFiles[index], oldPath, newPath);
    }
    final selected = _selectedPaths
        .map((path) => _remapPath(path, oldPath, newPath))
        .toSet();
    _selectedPaths
      ..clear()
      ..addAll(selected);
    if (_clipboardPaths != null) {
      for (var index = 0; index < _clipboardPaths!.length; index++) {
        _clipboardPaths![index] = _remapPath(
          _clipboardPaths![index],
          oldPath,
          newPath,
        );
      }
    }
    if (favoritesChanged) {
      _updateFavoriteState(oldPath, false);
      _updateFavoriteState(newPath, true);
      _queueFavoritesSave();
    }
    _queueRecentSave();
  }

  bool isFavorite(String path) => _favorites.contains(path);

  void startSelectionMode(String path) {
    _selectionMode = true;
    _selectedPaths.add(path);
    notifyListeners();
  }

  void clearSelection() {
    _selectionMode = false;
    _selectedPaths.clear();
    notifyListeners();
  }

  void toggleSelection(String path) {
    if (_selectedPaths.contains(path)) {
      _selectedPaths.remove(path);
      if (_selectedPaths.isEmpty) {
        _selectionMode = false;
      }
    } else {
      _selectedPaths.add(path);
    }
    notifyListeners();
  }

  void selectAll({Iterable<String>? paths}) {
    _selectedPaths.addAll(paths ?? _files.map((f) => f.path));
    _selectionMode = _selectedPaths.isNotEmpty;
    notifyListeners();
  }

  void copyToClipboard({Iterable<String>? paths, bool move = false}) {
    if (_clipboardBusy) return;
    _clipboardPaths = List<String>.from(paths ?? _selectedPaths);
    _remoteClipboard = null;
    _clipboardIsMove = move;
    clearSelection();
    notifyListeners();
  }

  void queueRemote(RemoteTransferItem item, {required bool move}) {
    queueRemoteItems([item], move: move);
  }

  void queueRemoteItems(
    Iterable<RemoteTransferItem> items, {
    required bool move,
  }) {
    if (_clipboardBusy) return;
    final selected = List<RemoteTransferItem>.of(items);
    if (selected.isEmpty) return;
    _remoteClipboard = selected;
    _clipboardPaths = null;
    _clipboardIsMove = move;
    notifyListeners();
  }

  Future<String?> pasteClipboard({
    String? localDestination,
    NetworkFtpSession? remoteDestination,
    NetworkLocation? destinationLocation,
    String? remotePath,
  }) async {
    if (_clipboardBusy || !hasClipboard) return null;
    _clipboardBusy = true;
    notifyListeners();
    final destination = localDestination ?? _currentPath;
    final moving = _clipboardIsMove;
    String? issue;
    try {
      final remoteSource = _remoteClipboard;
      if (remoteSource != null) {
        final failed = <RemoteTransferItem>[];
        var originalsKept = 0;
        for (final item in remoteSource) {
          try {
            final warning = await _pasteRemote(
              item,
              moving,
              destination,
              remoteDestination,
              destinationLocation,
              remotePath,
            );
            if (warning != null) originalsKept++;
          } catch (error) {
            failed.add(item);
            issue = error is FileSystemException
                ? error.message
                : 'A transfer failed.';
          }
        }
        _remoteClipboard = failed.isEmpty ? null : failed;
        if (failed.isNotEmpty) {
          issue = '${failed.length} item(s) could not be pasted. ${issue ?? ''}'
              .trim();
        }
        if (originalsKept > 0) {
          issue =
              '${issue ?? ''} $originalsKept remote original(s) could not be fully removed after copying.'
                  .trim();
        }
      } else {
        final failed = <String>[];
        var originalsKept = 0;
        for (final path in List<String>.of(clipboardPaths)) {
          try {
            final directory = await Directory(path).exists();
            if (remoteDestination != null) {
              final snapshot = moving ? <String, FileStat>{} : null;
              await NetworkTransfer.upload(
                remoteDestination,
                path,
                snapshot: snapshot,
              );
              if (moving) {
                var removed = false;
                try {
                  removed = await NetworkTransfer.removeLocalCopied(
                    path,
                    snapshot!,
                  );
                } catch (_) {
                  // The remote copy is already published; do not retry the upload.
                }
                if (!removed) {
                  originalsKept++;
                } else {
                  _removePathReferences(path);
                }
              }
            } else {
              final ok = await _pasteLocal(
                path,
                destination,
                directory,
                moving,
              );
              if (!ok) {
                failed.add(path);
              } else if (moving &&
                  p.normalize(p.dirname(path)) != p.normalize(destination)) {
                _removePathReferences(path);
              }
            }
          } catch (error) {
            issue = error is FileSystemException
                ? error.message
                : 'A transfer failed.';
            failed.add(path);
          }
          await FileService.invalidateDirectoryCache(p.dirname(path));
        }
        _clipboardPaths = failed.isEmpty ? null : failed;
        if (failed.isNotEmpty) {
          issue = '${failed.length} item(s) could not be pasted. ${issue ?? ''}'
              .trim();
        }
        if (originalsKept > 0) {
          issue =
              '${issue ?? ''} $originalsKept original(s) could not be removed after copying.'
                  .trim();
        }
      }
      if (!hasClipboard) _clipboardIsMove = false;
      if (remoteDestination == null) {
        await FileService.invalidateDirectoryCache(destination);
      }
      invalidateCache();
      await refresh();
    } catch (error) {
      issue = error is FileSystemException
          ? error.message
          : 'The transfer failed. Try connecting to the server again.';
    } finally {
      _clipboardBusy = false;
      _lastError = issue;
      if (!_disposed) notifyListeners();
    }
    return issue;
  }

  Future<bool> _pasteLocal(
    String path,
    String destination,
    bool directory,
    bool move,
  ) => directory
      ? (move
            ? FileService.moveDirectory(path, destination)
            : FileService.copyDirectory(path, destination))
      : (move
            ? FileService.moveFile(path, destination)
            : FileService.copyFile(path, destination));

  Future<String?> _pasteRemote(
    RemoteTransferItem source,
    bool move,
    String destination,
    NetworkFtpSession? remoteDestination,
    NetworkLocation? destinationLocation,
    String? remotePath,
  ) async {
    final entry = source.entry;
    if (remoteDestination != null &&
        destinationLocation != null &&
        remotePath != null &&
        source.isOn(destinationLocation)) {
      final from = p.posix.normalize(source.directory);
      final to = p.posix.normalize(remotePath);
      final sourcePath = p.posix.join(from, entry.name);
      if (entry.isDirectory &&
          (sourcePath == to || p.posix.isWithin(sourcePath, to))) {
        throw const FileSystemException(
          'Choose a folder outside the source folder.',
        );
      }
      if (move) {
        if (from == to) return null;
        await NetworkTransfer.checkDestination(remoteDestination, entry.name);
        if (await remoteDestination.moveFrom(source.directory, entry.name)) {
          return null;
        }
        // Some servers reject renames between directories. The copy path
        // below publishes the destination before removing the source.
      }
    }
    final session = await source.connect();
    Directory? staging;
    try {
      staging = await Directory.systemTemp.createTemp('colibry-transfer-');
      final path = p.join(staging.path, entry.name);
      final snapshot = <String, RemoteFileEntry>{};
      await NetworkTransfer.download(session, entry, path, snapshot);
      if (remoteDestination != null) {
        await NetworkTransfer.upload(remoteDestination, path);
      } else if (!await _pasteLocal(
        path,
        destination,
        entry.isDirectory,
        false,
      )) {
        throw const FileSystemException(
          'Could not write to the selected local folder.',
        );
      }
      if (move) {
        try {
          if (await NetworkTransfer.removeCopied(
            session,
            entry,
            path,
            snapshot,
          )) {
            return null;
          }
        } catch (_) {
          // The destination copy remains valid if the source cannot be removed.
        }
        return 'Copied successfully, but the remote original could not be fully removed.';
      }
      return null;
    } finally {
      await session.close();
      try {
        await staging?.delete(recursive: true);
      } catch (_) {}
    }
  }

  void clearClipboard() {
    if (_clipboardBusy) return;
    _clipboardPaths = null;
    _remoteClipboard = null;
    _clipboardIsMove = false;
    notifyListeners();
  }

  /// Moves the current selection to the trash (or deletes it at once when the
  /// retention is 0 days). Returns what happened so the UI can offer Undo.
  Future<TrashOutcome> trashSelected() async {
    final outcome = TrashOutcome();
    final removed = <String>{};
    final paths = List<String>.from(_selectedPaths);
    final permanent = _trashRetentionDays <= 0;
    for (final path in paths) {
      if (permanent) {
        final isDirectory = await Directory(path).exists();
        final ok = isDirectory
            ? await FileService.deleteDirectory(path)
            : await FileService.deleteFile(path);
        if (ok) {
          outcome.permanentlyDeleted++;
          removed.add(path);
        } else {
          outcome.failed++;
        }
      } else {
        final entry = await TrashService.moveToTrash(path);
        if (entry != null) {
          outcome.trashed.add(entry);
          removed.add(path);
        } else {
          outcome.failed++;
          outcome.error ??= TrashService.lastError;
        }
      }
    }
    _selectedPaths.clear();
    _selectionMode = false;
    for (final path in removed) {
      _removePathReferences(path);
    }
    if (removed.isNotEmpty) {
      _files = _files.where((f) => !removed.contains(f.path)).toList();
      _allFiles = _allFiles.where((f) => !removed.contains(f.path)).toList();
      for (final parent in removed.map(p.dirname).toSet()) {
        invalidateCache(parent);
        unawaited(FileService.invalidateDirectoryCache(parent));
      }
      unawaited(refresh(silent: true));
    }
    if (outcome.failed > 0) {
      _lastError =
          outcome.error ?? '${outcome.failed} item(s) could not be deleted.';
    }
    notifyListeners();
    return outcome;
  }

  /// Applies the retention policy right now (also runs at startup).
  Future<int> purgeTrash() async {
    try {
      return await TrashService.purgeExpired(_trashRetentionDays);
    } catch (error) {
      debugPrint('Files: trash purge failed: $error');
      return 0;
    }
  }

  Future<void> setTrashRetentionDays(int days) async {
    _trashRetentionDays = TrashService.retentionOptions.contains(days)
        ? days
        : TrashService.defaultRetentionDays;
    await _settingsService.setTrashRetentionDays(_trashRetentionDays);
    await purgeTrash();
    notifyListeners();
  }

  /// Restores trash entries and refreshes the current folder.
  Future<int> restoreTrash(List<TrashEntry> entries) async {
    var restored = 0;
    for (final entry in entries) {
      if (await TrashService.restore(entry) != null) restored++;
    }
    invalidateCache();
    await refresh(silent: true);
    return restored;
  }

  /// Permanently deletes every item in the trash.
  Future<void> emptyTrash() async {
    await TrashService.empty();
    notifyListeners();
  }

  Future<bool> createFolder(String name) async {
    final success = await FileService.createFolder(_currentPath, name);
    if (!success) return false;
    invalidateCache(_currentPath);
    await refresh();
    return true;
  }

  Future<bool> createFile(String name) async {
    final success = await FileService.createFile(_currentPath, name);
    if (!success) return false;
    invalidateCache(_currentPath);
    await refresh();
    return true;
  }

  Future<bool> renameFile(String filePath, String newName) async {
    final success = await FileService.renameFile(filePath, newName);
    if (!success) return false;
    final newPath = p.join(p.dirname(filePath), newName.trim());
    _replacePathReferences(filePath, newPath);
    invalidateCache();
    await refresh();
    return true;
  }

  Future<bool> extractArchive(String archivePath) async {
    final baseName = p.basenameWithoutExtension(archivePath);
    final destDir = p.join(_currentPath, baseName);
    final success = await FileService.extractArchive(archivePath, destDir);
    if (!success) return false;
    invalidateCache();
    await refresh();
    return true;
  }

  Future<bool> compressFiles(String outputName) async {
    final safeName = FileService.normalizeCompressionName(outputName);
    if (safeName == null) return false;
    final outputPath = p.join(_currentPath, safeName);
    final success = await FileService.compressFiles(
      _selectedPaths.toList(),
      outputPath,
    );
    if (!success) return false;
    clearSelection();
    invalidateCache();
    await refresh();
    return true;
  }

  Future<List<FileItem>> searchDeep(String query) async {
    _searchDebounce?.cancel();
    _searchToken?.cancel();
    final normalizedQuery = query.trim();
    if (normalizedQuery.isEmpty) {
      _operationId++;
      _restoreDirectoryAfterDeepSearch();
      _searchQuery = '';
      _isLoading = false;
      _applyFilters();
      notifyListeners();
      return _files;
    }

    final path = _currentPath;
    final operationId = ++_operationId;
    final token = FileOperationToken();
    _searchToken = token;
    if (_deepSearchPath != path) {
      _directoryFilesBeforeDeepSearch = List<FileItem>.from(_allFiles);
      _deepSearchPath = path;
    }
    _searchQuery = normalizedQuery;
    _isLoading = true;
    notifyListeners();

    final results = await FileService.searchFiles(
      path,
      normalizedQuery,
      showHidden: _showHidden,
      token: token,
    );
    if (!_isCurrentOperation(operationId, path) || token.isCancelled) {
      if (_isCurrentOperation(operationId, path) && token.isCancelled) {
        _isLoading = false;
        if (identical(_searchToken, token)) _searchToken = null;
        notifyListeners();
      }
      return [];
    }
    _allFiles = _withFavoriteState(results);
    _files = List<FileItem>.from(_allFiles);
    _sortFiles();

    _isLoading = false;
    if (identical(_searchToken, token)) _searchToken = null;
    notifyListeners();
    return results;
  }

  void _restoreDirectoryAfterDeepSearch() {
    if (_deepSearchPath != _currentPath ||
        _directoryFilesBeforeDeepSearch == null) {
      return;
    }
    _allFiles = _directoryFilesBeforeDeepSearch!;
    _directoryFilesBeforeDeepSearch = null;
    _deepSearchPath = null;
  }

  void addToRecent(String path) {
    _recentFiles.remove(path);
    _recentFiles.insert(0, path);
    if (_recentFiles.length > 50) {
      _recentFiles.removeRange(50, _recentFiles.length);
    }
    _queueRecentSave();
    notifyListeners();
  }

  Future<Map<FileCategory, CategoryStats>> getCategoryBreakdown({
    List<String>? basePaths,
    int maxDepth = 6,
  }) async {
    final paths = basePaths ?? [await FileService.getInternalStoragePath()];
    final cacheKey = '${paths.join('|')}|$maxDepth|$_showHidden';
    final now = DateTime.now();
    final cached = _breakdownCache[cacheKey];
    if (cached != null &&
        now.difference(cached.scannedAt).inSeconds <
            _categoryCacheMaxAgeSeconds) {
      return cached.breakdown;
    }

    final inFlight = _breakdownInFlight[cacheKey];
    if (inFlight != null) return inFlight;

    final token = FileOperationToken();
    _indexTokens[cacheKey] = token;
    final future = _computeBreakdownInternal(paths, maxDepth, token: token);
    _breakdownInFlight[cacheKey] = future;
    try {
      final result = await future;
      if (!token.isCancelled) {
        _breakdownCache[cacheKey] = _BreakdownCacheEntry(
          breakdown: result,
          scannedAt: DateTime.now(),
        );
      }
      return result;
    } finally {
      if (identical(_breakdownInFlight[cacheKey], future)) {
        _breakdownInFlight.remove(cacheKey);
      }
      if (identical(_indexTokens[cacheKey], token)) {
        _indexTokens.remove(cacheKey);
      }
    }
  }

  Future<Map<FileCategory, CategoryStats>> _computeBreakdownInternal(
    List<String> paths,
    int maxDepth, {
    FileOperationToken? token,
  }) async {
    final breakdown = <FileCategory, CategoryStats>{
      for (final c in FileCategory.values)
        c: const CategoryStats(count: 0, totalSize: 0),
    };
    final budget = FileScanBudget();

    for (final base in paths) {
      try {
        final dir = Directory(base);
        if (!await dir.exists()) continue;
        await _walkForBreakdown(
          dir,
          breakdown,
          0,
          maxDepth,
          token: token,
          budget: budget,
        );
      } catch (e) {
        debugPrint('Breakdown scan error at $base: $e');
      }
    }
    return breakdown;
  }

  // Cache of category -> files across the entire storage. Keyed by the
  // base paths that were scanned so navigating to a category is instant
  // the second time around.
  final Map<String, _CategoryCacheEntry> _categoryCache = {};
  final Map<String, _BreakdownCacheEntry> _breakdownCache = {};
  final Map<String, Future<Map<FileCategory, CategoryStats>>>
  _breakdownInFlight = {};
  static const int _categoryCacheMaxAgeSeconds = 30;

  FileCategory? _categoryFromString(String category) {
    switch (category) {
      case 'image':
      case 'images':
        return FileCategory.image;
      case 'video':
      case 'videos':
        return FileCategory.video;
      case 'audio':
        return FileCategory.audio;
      case 'document':
      case 'documents':
        return FileCategory.document;
      case 'archive':
      case 'archives':
        return FileCategory.archive;
      case 'apk':
      case 'apks':
        return FileCategory.apk;
      default:
        return null;
    }
  }

  /// Returns every file under [basePath] that matches [category].
  ///
  /// Unlike the old implementation this does NOT use [FileService.searchFiles]
  /// (which is recursive-but-capped at 200). It walks the directory tree
  /// using [Directory.list] in parallel, classifies each file via its
  /// existing [FileItem.typeCategory] logic and caches the result so
  /// opening a category is instant the second time.
  Future<List<FileItem>> getFilesByCategory(
    String category, {
    List<String>? basePaths,
    int maxDepth = 6,
  }) async {
    final cat = _categoryFromString(category);
    if (cat == null) return [];

    final paths = basePaths ?? [await FileService.getInternalStoragePath()];

    final now = DateTime.now();
    final cacheKey = '$category|${paths.join('|')}|$maxDepth|$_showHidden';
    final cached = _categoryCache[category];
    if (cached != null &&
        cached.basePaths.join('|') == paths.join('|') &&
        cached.maxDepth == maxDepth &&
        cached.showHidden == _showHidden &&
        now.difference(cached.scannedAt).inSeconds <
            _categoryCacheMaxAgeSeconds) {
      return cached.files;
    }

    final inFlight = _categoryInFlight[cacheKey];
    if (inFlight != null) return inFlight;

    final token = FileOperationToken();
    _indexTokens[cacheKey] = token;
    final future = _getFilesByCategory(
      category,
      cat,
      paths,
      maxDepth,
      now,
      token,
    );
    _categoryInFlight[cacheKey] = future;
    try {
      return await future;
    } finally {
      if (identical(_categoryInFlight[cacheKey], future)) {
        _categoryInFlight.remove(cacheKey);
      }
      if (identical(_indexTokens[cacheKey], token)) {
        _indexTokens.remove(cacheKey);
      }
    }
  }

  final Map<String, Future<List<FileItem>>> _categoryInFlight = {};

  Future<List<FileItem>> _getFilesByCategory(
    String category,
    FileCategory cat,
    List<String> paths,
    int maxDepth,
    DateTime scannedAt,
    FileOperationToken token,
  ) async {
    final all = <FileItem>[];
    final budget = FileScanBudget();
    for (final base in paths) {
      try {
        final dir = Directory(base);
        if (!await dir.exists()) continue;
        await _walkForCategory(
          dir,
          cat,
          all,
          0,
          maxDepth,
          token: token,
          budget: budget,
        );
      } catch (e) {
        debugPrint('Category scan error at $base: $e');
      }
    }

    if (!token.isCancelled) {
      _categoryCache[category] = _CategoryCacheEntry(
        files: all,
        basePaths: paths,
        scannedAt: scannedAt,
        maxDepth: maxDepth,
        showHidden: _showHidden,
      );
    }
    return all;
  }

  Future<void> _walkForCategory(
    Directory dir,
    FileCategory cat,
    List<FileItem> sink,
    int depth,
    int maxDepth, {
    FileOperationToken? token,
    required FileScanBudget budget,
  }) async {
    if (token?.isCancelled == true) return;
    if (depth > maxDepth) {
      budget.truncated = true;
      return;
    }
    if (!budget.enterDirectory(token)) return;
    List<FileSystemEntity> entities;
    try {
      entities = await dir.list(followLinks: false).toList();
    } catch (_) {
      return;
    }
    final candidates = <FileItem>[];
    final subdirs = <Directory>[];
    for (final entity in entities) {
      if (token?.isCancelled == true) return;
      if (!budget.visitEntry(token)) return;
      final name = p.basename(entity.path);
      // Hidden entries follow the same visibility setting as directory lists.
      if (!showHidden && name.startsWith('.')) continue;
      // dir.list(followLinks: false) already reports the entity type, so a
      // separate FileSystemEntity.type() syscall per entry is not needed.
      if (entity is Directory) {
        final lower = name.toLowerCase();
        if (lower == 'android' ||
            lower == 'data' ||
            lower == 'obb' ||
            lower == 'cache' ||
            lower == '.thumbnails' ||
            lower == 'thumbnails' ||
            lower == 'system' ||
            lower == 'proc') {
          continue;
        }
        subdirs.add(entity);
      } else if (entity is File) {
        try {
          final ext = p.extension(name).toLowerCase();
          final mime =
              mime_pkg.lookupMimeType(entity.path) ??
              'application/octet-stream';
          final fi = FileItem(
            name: name,
            path: entity.path,
            isDirectory: false,
            size: 0,
            modifiedDate: DateTime.fromMillisecondsSinceEpoch(0),
            extension: ext,
            mimeType: mime,
            isHidden: name.startsWith('.'),
          );
          if (fi.typeCategory == cat) {
            candidates.add(fi);
          }
        } catch (_) {}
      }
    }
    // Hydrate stat info with bounded concurrency for matched files.
    if (candidates.isNotEmpty) {
      sink.addAll(await _hydrateCategoryFiles(candidates, token: token));
    }
    for (final sub in subdirs) {
      await _walkForCategory(
        sub,
        cat,
        sink,
        depth + 1,
        maxDepth,
        token: token,
        budget: budget,
      );
    }
  }

  Future<List<FileItem>> _hydrateCategoryFiles(
    List<FileItem> candidates, {
    int concurrency = 8,
    FileOperationToken? token,
  }) async {
    final results = List<FileItem?>.filled(candidates.length, null);
    var nextIndex = 0;

    Future<void> worker() async {
      while (nextIndex < candidates.length) {
        if (token?.isCancelled == true) return;
        final index = nextIndex++;
        final candidate = candidates[index];
        try {
          final stat = await File(candidate.path).stat();
          results[index] = candidate.copyWith(
            size: stat.size,
            modifiedDate: stat.modified,
          );
        } catch (_) {
          results[index] = null;
        }
      }
    }

    final workerCount = concurrency.clamp(1, candidates.length).toInt();
    await Future.wait(List.generate(workerCount, (_) => worker()));
    return results.whereType<FileItem>().toList(growable: false);
  }

  Future<void> _walkForBreakdown(
    Directory dir,
    Map<FileCategory, CategoryStats> breakdown,
    int depth,
    int maxDepth, {
    FileOperationToken? token,
    required FileScanBudget budget,
  }) async {
    if (token?.isCancelled == true) return;
    if (depth > maxDepth) {
      budget.truncated = true;
      return;
    }
    if (!budget.enterDirectory(token)) return;
    List<FileSystemEntity> entities;
    try {
      entities = await dir.list(followLinks: false).toList();
    } catch (_) {
      return;
    }
    for (final entity in entities) {
      if (token?.isCancelled == true) return;
      if (!budget.visitEntry(token)) return;
      final name = p.basename(entity.path);
      if (!showHidden && name.startsWith('.')) continue;
      // Reuse the types already produced by Directory.list.
      if (entity is Directory) {
        final lower = name.toLowerCase();
        if (lower == 'android' ||
            lower == 'data' ||
            lower == 'obb' ||
            lower == 'cache' ||
            lower == '.thumbnails' ||
            lower == 'thumbnails' ||
            lower == 'system' ||
            lower == 'proc') {
          continue;
        }
        await _walkForBreakdown(
          entity,
          breakdown,
          depth + 1,
          maxDepth,
          token: token,
          budget: budget,
        );
      } else if (entity is File) {
        try {
          final ext = p.extension(name).toLowerCase();
          final mime =
              mime_pkg.lookupMimeType(entity.path) ??
              'application/octet-stream';
          final fi = FileItem(
            name: name,
            path: entity.path,
            isDirectory: false,
            size: 0,
            modifiedDate: DateTime.fromMillisecondsSinceEpoch(0),
            extension: ext,
            mimeType: mime,
            isHidden: name.startsWith('.'),
          );
          final cat = fi.typeCategory;
          final stat = await entity.stat();
          final prev = breakdown[cat]!;
          breakdown[cat] = CategoryStats(
            count: prev.count + 1,
            totalSize: prev.totalSize + stat.size,
          );
        } catch (_) {}
      }
    }
  }

  void invalidateCategoryCache() {
    _cancelIndexing();
    _categoryCache.clear();
    _breakdownCache.clear();
    _breakdownInFlight.clear();
    _categoryInFlight.clear();
  }

  void _cancelIndexing() {
    _searchToken?.cancel();
    for (final token in _indexTokens.values) {
      token.cancel();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _operationId++;
    _searchDebounce?.cancel();
    _cancelIndexing();
    super.dispose();
  }

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }
}

class CategoryStats {
  final int count;
  final int totalSize;

  const CategoryStats({required this.count, required this.totalSize});
}

/// Result of a trash action: entries that can be restored, items erased at
/// once (0-day retention) and failures.
class TrashOutcome {
  final List<TrashEntry> trashed = [];
  int permanentlyDeleted = 0;
  int failed = 0;
  String? error;

  bool get isEmpty => trashed.isEmpty && permanentlyDeleted == 0;
}

class _CategoryCacheEntry {
  final List<FileItem> files;
  final List<String> basePaths;
  final DateTime scannedAt;
  final int maxDepth;
  final bool showHidden;

  const _CategoryCacheEntry({
    required this.files,
    required this.basePaths,
    required this.scannedAt,
    required this.maxDepth,
    required this.showHidden,
  });
}

class _BreakdownCacheEntry {
  final Map<FileCategory, CategoryStats> breakdown;
  final DateTime scannedAt;

  const _BreakdownCacheEntry({
    required this.breakdown,
    required this.scannedAt,
  });
}
