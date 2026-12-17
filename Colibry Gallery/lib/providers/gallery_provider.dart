import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import '../models/media_item.dart';
import '../models/album.dart';
import '../services/media_service.dart';
import '../services/native_media_service.dart';
import '../services/settings_service.dart';
import '../services/gallery_database.dart';

enum ViewMode { grid, timeline }

enum GridSize { small, medium, large }

enum SortOrder { dateDesc, dateAsc, nameAsc, nameDesc, sizeDesc, sizeAsc }

class GalleryProvider extends ChangeNotifier {
  final MediaService _mediaService;
  final SettingsService _settingsService;

  List<MediaItem> _allMedia = [];
  List<MediaItem>? _storageStatsSource;
  int _storageStatsCount = -1;
  Future<StorageStats>? _storageStatsFuture;
  List<Album> _albums = [];
  List<Album> _userAlbums = [];
  Map<String, Set<String>> _albumItems = {};
  Set<String> _hiddenIds = {};
  Set<String> _favoriteIds = {};

  /// Last error message from a load attempt, exposed to the UI for the
  /// empty-state diagnostic chip. Cleared on every successful load.
  String? _lastError;
  bool _scanTruncated = false;

  String _currentAlbumId = 'all';
  ViewMode _viewMode = ViewMode.grid;
  GridSize _gridSize = GridSize.medium;
  SortOrder _sortOrder = SortOrder.dateDesc;
  String _searchQuery = '';
  String _filterType = 'all';
  bool _loading = false;
  bool _showHidden = false;
  bool _permissionGranted = false;
  bool _fullStorageAccess = false;
  bool _settingsLoaded = false;
  bool _multiSelectMode = false;
  int _mediaOperation = 0;
  bool _backgroundRefreshing = false;
  bool _videoAutoplay = true;
  final Map<String, MediaItem> _selectedMedia = {};

  /// Cached computed values — recalculated lazily via [_recomputeCache].
  List<MediaItem> _cachedFiltered = [];
  ({int images, int videos, int gifs, int total}) _cachedCounts = (
    images: 0,
    videos: 0,
    gifs: 0,
    total: 0,
  );
  bool _dirty = true;

  GalleryProvider(this._mediaService, this._settingsService);

  List<MediaItem> get allMedia => _allMedia;
  List<Album> get albums {
    final user = _userAlbums
        .map((a) => a.copyWith(mediaCount: _albumItems[a.id]?.length ?? 0))
        .toList();
    return [..._albums, ...user];
  }

  List<Album> get userAlbums => _userAlbums;
  Set<String> get hiddenIds => _hiddenIds;
  List<String> get favoriteIds => List.unmodifiable(_favoriteIds);
  bool isFavorite(String id) => _favoriteIds.contains(id);
  String? get lastError => _lastError;
  bool get scanTruncated => _scanTruncated;
  String get currentAlbumId => _currentAlbumId;
  ViewMode get viewMode => _viewMode;
  GridSize get gridSize => _gridSize;
  SortOrder get sortOrder => _sortOrder;
  String get searchQuery => _searchQuery;
  String get filterType => _filterType;
  bool get loading => _loading;
  bool get showHidden => _showHidden;
  bool get permissionGranted => _permissionGranted;
  bool get fullStorageAccess => _fullStorageAccess;
  bool get settingsLoaded => _settingsLoaded;
  bool get multiSelectMode => _multiSelectMode;
  bool get videoAutoplay => _videoAutoplay;
  List<MediaItem> get selectedMedia =>
      _selectedMedia.values.toList(growable: false);
  bool isSelected(String id) => _selectedMedia.containsKey(id);
  bool get supportsTrash => _mediaService.supportsTrash;

  Future<void> setVideoAutoplay(bool value) async {
    if (_videoAutoplay == value) return;
    _videoAutoplay = value;
    notifyListeners();
    try {
      await _settingsService.setVideoAutoplay(value);
    } catch (e) {
      debugPrint('Error saving video autoplay: $e');
    }
  }

  int get gridCrossAxisCount {
    switch (_gridSize) {
      case GridSize.small:
        return 5;
      case GridSize.medium:
        return 3;
      case GridSize.large:
        return 2;
    }
  }

  MediaService get service => _mediaService;

  List<MediaItem> get filteredMedia {
    if (_dirty) _recomputeCache();
    return _cachedFiltered;
  }

  void _recomputeCache() {
    Iterable<MediaItem> result = _allMedia;
    if (!_showHidden) {
      result = result.where((m) => !m.isHidden && !_hiddenIds.contains(m.id));
    }
    if (_filterType != 'all') {
      switch (_filterType) {
        case 'images':
          result = result.where(
            (m) => m.type == MediaType.image || m.type == MediaType.gif,
          );
          break;
        case 'videos':
          result = result.where((m) => m.type == MediaType.video);
          break;
        case 'gifs':
          result = result.where((m) => m.type == MediaType.gif);
          break;
      }
    }
    if (_searchQuery.isNotEmpty) {
      final q = _searchQuery.toLowerCase();
      result = result.where(
        (m) =>
            m.name.toLowerCase().contains(q) ||
            m.path.toLowerCase().contains(q),
      );
    }
    _cachedFiltered = _applyAlbumFilter(result).toList();
    _sortMedia(_cachedFiltered);

    // Keep counts synchronized with all media, visibility and mutation paths.
    int i = 0, v = 0, g = 0;
    for (final m in _allMedia) {
      if (!_showHidden && (m.isHidden || _hiddenIds.contains(m.id))) continue;
      switch (m.type) {
        case MediaType.image:
          i++;
          break;
        case MediaType.video:
          v++;
          break;
        case MediaType.gif:
          g++;
          break;
      }
    }
    _cachedCounts = (images: i, videos: v, gifs: g, total: i + v + g);
    _dirty = false;
  }

  Iterable<MediaItem> _applyAlbumFilter(Iterable<MediaItem> media) {
    switch (_currentAlbumId) {
      case 'photos':
        return media.where(
          (m) => m.type == MediaType.image || m.type == MediaType.gif,
        );
      case 'videos':
        return media.where((m) => m.type == MediaType.video);
      case 'camera':
        // Show items whose path is inside the DCIM tree, OR whose asset is
        // a photo/gif from the auto-detected camera album. Covers both
        // OEM MediaStore quirks and the disk-walked MANAGE_EXTERNAL_STORAGE
        // case.
        return media.where((m) {
          if (m.albumId == 'camera') return true;
          final p = m.path.toLowerCase();
          return p.contains('/dcim/') || p.contains('/camera/');
        });
      case 'favorites':
        return media.where((m) => _favoriteIds.contains(m.id));
      case 'recent':
        final sorted = media.toList()..sort(_compareDateDesc);
        return sorted.take(50);
      case 'all':
        return media;
      default:
        final set = _albumItems[_currentAlbumId];
        if (set != null) {
          return media.where((m) => set.contains(m.id));
        }
        return media;
    }
  }

  List<MediaItem> get favorites =>
      _allMedia.where((m) => _favoriteIds.contains(m.id)).toList();

  List<MediaItem> get recentMedia {
    final sorted = List<MediaItem>.from(_allMedia)
      ..sort((a, b) => b.modifiedDate.compareTo(a.modifiedDate));
    return sorted.take(50).toList();
  }

  /// Total media broken down by type. Used by the storage card on the home
  /// screen and the per-album counters.
  ({int images, int videos, int gifs, int total}) get mediaCounts {
    if (_dirty) _recomputeCache();
    return _cachedCounts;
  }

  int _compareDateDesc(MediaItem a, MediaItem b) {
    final result = b.modifiedDate.compareTo(a.modifiedDate);
    return result != 0 ? result : a.id.compareTo(b.id);
  }

  int _compareDateAsc(MediaItem a, MediaItem b) {
    final result = a.modifiedDate.compareTo(b.modifiedDate);
    return result != 0 ? result : a.id.compareTo(b.id);
  }

  void _sortMedia(List<MediaItem> media) {
    switch (_sortOrder) {
      case SortOrder.dateDesc:
        media.sort(_compareDateDesc);
        break;
      case SortOrder.dateAsc:
        media.sort(_compareDateAsc);
        break;
      case SortOrder.nameAsc:
        media.sort(
          (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
        );
        break;
      case SortOrder.nameDesc:
        media.sort(
          (a, b) => b.name.toLowerCase().compareTo(a.name.toLowerCase()),
        );
        break;
      case SortOrder.sizeDesc:
        media.sort((a, b) => b.size.compareTo(a.size));
        break;
      case SortOrder.sizeAsc:
        media.sort((a, b) => a.size.compareTo(b.size));
        break;
    }
  }

  Future<void> loadSettings() async {
    try {
      // Cleanup is maintenance work; it must never delay the cached gallery.
      unawaited(_mediaService.cleanupTempFiles());

      // Shared preferences and the small SQLite lookups are independent.
      // Reading them together shortens the cold-start critical path.
      final values = await Future.wait<dynamic>([
        _mediaService.bootstrap(),
        _settingsService.getViewMode(),
        _settingsService.getGridSize(),
        _settingsService.getShowHidden(),
        _settingsService.getVideoAutoplay(),
        _settingsService.getSortOrder(),
        _settingsService.getFullStorageAccess(),
        _settingsService.getPermissionGranted(),
        GalleryDatabase.instance.getFavorites(),
        GalleryDatabase.instance.getHidden(),
        GalleryDatabase.instance.getUserAlbums(),
        GalleryDatabase.instance.getAlbumItems(),
      ]);

      _viewMode = values[1] == 'timeline' ? ViewMode.timeline : ViewMode.grid;
      _gridSize = GridSize.values[(values[2] as int).clamp(0, 2)];
      _showHidden = values[3] as bool;
      _videoAutoplay = values[4] as bool;
      _sortOrder = SortOrder.values.firstWhere(
        (s) => s.name == values[5],
        orElse: () => SortOrder.dateDesc,
      );
      _fullStorageAccess = values[6] as bool;
      _permissionGranted = values[7] as bool;
      _favoriteIds = Set<String>.from(values[8] as List);
      _hiddenIds = Set<String>.from(values[9] as List);
      _userAlbums = List<Album>.from(values[10] as List);
      _albumItems = Map<String, Set<String>>.from(values[11] as Map);
    } catch (e) {
      debugPrint('Error loading settings: $e');
    } finally {
      _settingsLoaded = true;
      notifyListeners();
    }
  }

  Future<void> loadMedia() async {
    if (_loading) return;
    final operation = ++_mediaOperation;
    _loading = true;
    _lastError = null;
    _scanTruncated = false;
    notifyListeners();

    try {
      // The cached permission can be stale after an OS revoke, so always
      // re-check it before accepting a cached snapshot.
      final hasPermission = await _mediaService.hasPermission();
      if (operation != _mediaOperation) return;
      _permissionGranted = hasPermission;
      if (!hasPermission) {
        // Never keep a previously visible library after permission is revoked.
        _allMedia = [];
        _albums = [];
        _dirty = true;
        return;
      }

      final cached = await _mediaService.loadMediaCache();
      if (operation != _mediaOperation) return;
      if (cached != null && cached.isNotEmpty) {
        final cacheInfo = await Future.wait<dynamic>([
          _mediaService.loadAlbumCache(),
          _mediaService.isMediaCacheFresh(),
        ]);
        if (operation != _mediaOperation) return;

        _allMedia = cached;
        _albums =
            (cacheInfo[0] as List<Album>?) ?? _deriveAlbumsFromMedia(cached);
        final cacheFresh = cacheInfo[1] as bool;
        _fullStorageAccess = _mediaService.hasFullStorageAccess;
        _dirty = true;
        _loading = false;
        notifyListeners();

        final visibleIds = cached.take(gridCrossAxisCount * 4).map((m) => m.id);
        unawaited(
          _mediaService
              .batchLoadEntities(visibleIds)
              .then((_) => _mediaService.preloadThumbnails(visibleIds)),
        );
        if (!cacheFresh) unawaited(_backgroundRefresh(operation));
        return;
      }

      _fullStorageAccess = _mediaService.hasFullStorageAccess;
      final fresh = await _mediaService.getAllMedia();
      if (operation != _mediaOperation) return;
      _scanTruncated = _mediaService.lastScanTruncated;
      // Paint the first usable library while album enumeration continues.
      // The derived albums are temporary and replaced by the authoritative
      // native results, including empty/device-specific albums.
      _allMedia = fresh;
      _albums = _deriveAlbumsFromMedia(fresh);
      _dirty = true;
      _loading = false;
      notifyListeners();
      final visibleIds = fresh
          .take(gridCrossAxisCount * 4)
          .map((m) => m.id)
          .toList();
      unawaited(_mediaService.preloadThumbnails(visibleIds));
      final albums = await _mediaService.getAlbums();
      if (operation != _mediaOperation) return;
      _albums = albums;
      if (fresh.isNotEmpty) {
        unawaited(_mediaService.saveMediaCache(fresh));
        unawaited(_mediaService.saveAlbumCache(albums));
      } else {
        _lastError =
            'Media scan returned no items. Check photo permissions and retry.';
      }
      _dirty = true;
      notifyListeners();
    } catch (e) {
      if (operation == _mediaOperation) {
        _lastError = 'Unable to load the media library. Please retry.';
        debugPrint('Error loading media: $e');
        if (!_loading) notifyListeners();
      }
    } finally {
      if (operation == _mediaOperation && _loading) {
        _loading = false;
        notifyListeners();
      }
    }
  }

  /// Streams media pages as they are loaded so the UI can show the first
  /// batch immediately instead of waiting for the entire library.
  Future<void> loadMediaPaged({int pageSize = 200}) async {
    if (_loading) return;
    final operation = ++_mediaOperation;
    _loading = true;
    notifyListeners();

    try {
      if (!_permissionGranted) {
        return;
      }
      _fullStorageAccess = _mediaService.hasFullStorageAccess;

      _allMedia = [];
      _albums = await _mediaService.getAlbums();
      if (operation != _mediaOperation) return;
      notifyListeners();

      await for (final batch in _mediaService.getAllMediaStream(
        pageSize: pageSize,
      )) {
        if (!_loading || operation != _mediaOperation) break;
        _allMedia = [..._allMedia, ...batch];
        _dirty = true;
        notifyListeners();
      }
    } catch (e) {
      if (operation == _mediaOperation) {
        _lastError = 'Unable to load the media library. Please retry.';
        debugPrint('Error loading paged media: $e');
      }
    } finally {
      if (operation == _mediaOperation && _loading) {
        _loading = false;
        notifyListeners();
      }
    }
  }

  /// Asks the OS for the photo/video library permission. When [fullAccess]
  /// is true, also requests MANAGE_EXTERNAL_STORAGE on Android 11+ so the
  /// app can read the DCIM/Camera folder directly.
  Future<void> requestPermission({bool fullAccess = false}) async {
    _permissionGranted = await _mediaService.requestPermissions(
      fullAccess: fullAccess,
    );
    _fullStorageAccess = _mediaService.hasFullStorageAccess;
    if (_permissionGranted) {
      // loadMedia() handles its own notification chain (loading=true → notify,
      // then on completion loading=false → notify).  No intermediate notify
      // here so we never show the empty gallery between the grant and the
      // actual load.
      await loadMedia();
    } else {
      notifyListeners();
    }
  }

  /// Re-checks the OS-level permission state and, if it has been granted
  /// since the last call (or if a previous call got an answer out of sync
  /// with the cache), triggers a fresh media load.
  ///
  /// Intended to be called from the empty-state "Recheck permissions" /
  /// "Retry scan" button — it never throws a dialog at the user; the
  /// underlying `hasPermission()` is silent when permission is already
  /// granted, but will surface the system dialog if it is not.
  Future<void> recheckPermissions() async {
    final granted = await _mediaService.hasPermission();
    if (granted && !_permissionGranted) {
      _permissionGranted = true;
      _fullStorageAccess = _mediaService.hasFullStorageAccess;
      await _mediaService.clearMediaCache();
      await loadMedia();
    } else if (granted) {
      // Permission is still granted but the cache or scan went sideways;
      // nuke the cache and re-scan from scratch.
      await _mediaService.clearMediaCache();
      await refresh();
    } else {
      _permissionGranted = false;
      _fullStorageAccess = false;
      _allMedia = [];
      _albums = [];
      _dirty = true;
      notifyListeners();
    }
  }

  /// Nuclear option: nuke the cache, reset the in-memory state, and do a
  /// fresh full load.  Used by the "Force rescan" button in the empty state
  /// when the user is convinced the gallery should have items but the app
  /// disagrees.
  Future<void> forceRescan() async {
    _mediaOperation++;
    _loading = false;
    await _mediaService.clearMediaCache();
    _allMedia = [];
    _albums = [];
    _lastError = null;
    _dirty = true;
    notifyListeners();
    await loadMedia();
  }

  /// Force the gallery to show ONLY items found by a raw disk scan of the
  /// well-known media roots.  This bypasses the MediaStore entirely, which
  /// is useful when the system indexer is broken (e.g. some OEM ROMs
  /// silently stop indexing new photos after a system update) but the
  /// files are still on disk.
  ///
  /// If the disk scan returns items, they're added to the gallery as
  /// `disk:<path>` ids so the rest of the app can still operate on them
  /// (thumbnails, view, edit, share).
  Future<void> forceDiskScan() async {
    final operation = ++_mediaOperation;
    _loading = true;
    _lastError = null;
    notifyListeners();
    try {
      await _mediaService.clearMediaCache();
      final result = await _mediaService.scanDisk();
      if (operation != _mediaOperation) return;
      _allMedia = result.items;
      _albums = await _mediaService.getAlbums();
      if (operation != _mediaOperation) return;
      _scanTruncated = result.truncated;
      _dirty = true;
      if (result.skipped) {
        _lastError = 'Disk scan skipped: ${result.skipReason}';
      } else if (result.items.isEmpty) {
        _lastError =
            'Disk scan found 0 files in '
            '${result.dirsScanned} directories (${result.filesScanned} '
            'files inspected). Are the files in a non-standard folder?';
      } else {
        await _mediaService.saveMediaCache(_allMedia);
      }
    } catch (e) {
      if (operation == _mediaOperation) {
        _lastError = e.toString();
        debugPrint('Force disk scan error: $e');
      }
    } finally {
      if (operation == _mediaOperation) {
        _loading = false;
        notifyListeners();
      }
    }
  }

  /// Toggle MANAGE_EXTERNAL_STORAGE on Android 11+. The system call may not
  /// return immediately - the user has to go into system settings. We poll
  /// for a few seconds before giving up.
  Future<bool> toggleFullStorageAccess() async {
    if (_fullStorageAccess) {
      _fullStorageAccess = false;
      await _settingsService.setFullStorageAccess(false);
      notifyListeners();
      return true;
    }
    final granted = await _mediaService.requestPermissions(fullAccess: true);
    _fullStorageAccess = _mediaService.hasFullStorageAccess;
    if (granted) {
      await _mediaService.clearMediaCache();
      await loadMedia();
    } else {
      notifyListeners();
    }
    return _fullStorageAccess;
  }

  Future<StorageStats> getStorageStats() {
    if (!identical(_storageStatsSource, _allMedia) ||
        _storageStatsCount != _allMedia.length ||
        _storageStatsFuture == null) {
      _storageStatsSource = _allMedia;
      _storageStatsCount = _allMedia.length;
      _storageStatsFuture = _mediaService.getStorageStats(_allMedia);
    }
    return _storageStatsFuture!;
  }

  Future<void> setAlbum(String albumId) async {
    _currentAlbumId = albumId;
    _dirty = true;
    notifyListeners();
  }

  Future<void> setViewMode(ViewMode mode) async {
    if (_viewMode == mode) return;
    _viewMode = mode;
    notifyListeners();
    await _settingsService.setViewMode(mode.name);
  }

  Future<void> setGridSize(GridSize size) async {
    if (_gridSize == size) return;
    _gridSize = size;
    notifyListeners();
    await _settingsService.setGridSize(size.index);
  }

  Future<void> setSortOrder(SortOrder order) async {
    if (_sortOrder == order) return;
    _sortOrder = order;
    _dirty = true;
    notifyListeners();
    await _settingsService.setSortOrder(order.name);
  }

  void setFilterType(String type) {
    _filterType = type;
    _dirty = true;
    notifyListeners();
  }

  void search(String query) {
    _searchQuery = query;
    _dirty = true;
    notifyListeners();
  }

  Future<void> toggleFavorite(String mediaId) async {
    _dirty = true;
    if (_favoriteIds.contains(mediaId)) {
      _favoriteIds.remove(mediaId);
      await GalleryDatabase.instance.removeFavorite(mediaId);
    } else {
      _favoriteIds.add(mediaId);
      await GalleryDatabase.instance.addFavorite(mediaId);
    }
    notifyListeners();
  }

  /// Create a user album backed by SQLite. Returns the new album's id.
  Future<String> createUserAlbum(String name) async {
    final trimmed = name.trim();
    final id =
        'ua_${DateTime.now().microsecondsSinceEpoch}'
        '_${Random().nextInt(99999)}';
    final album = Album(
      id: id,
      name: trimmed,
      createdAt: DateTime.now(),
      isAuto: false,
    );
    await GalleryDatabase.instance.insertAlbum(album);
    _userAlbums.add(album);
    _albumItems[id] = <String>{};
    notifyListeners();
    return id;
  }

  Future<void> renameUserAlbum(String id, String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    await GalleryDatabase.instance.updateAlbumName(id, trimmed);
    final idx = _userAlbums.indexWhere((a) => a.id == id);
    if (idx != -1) {
      _userAlbums[idx] = _userAlbums[idx].copyWith(name: trimmed);
    }
    notifyListeners();
  }

  Future<void> deleteUserAlbum(String id) async {
    await GalleryDatabase.instance.deleteAlbum(id);
    _userAlbums.removeWhere((a) => a.id == id);
    _albumItems.remove(id);
    if (_currentAlbumId == id) {
      _currentAlbumId = 'all';
      _dirty = true;
    }
    notifyListeners();
  }

  Future<void> addItemsToAlbum(String albumId, List<String> mediaIds) async {
    if (mediaIds.isEmpty) return;
    await GalleryDatabase.instance.addItemsToAlbum(albumId, mediaIds);
    final set = _albumItems.putIfAbsent(albumId, () => <String>{});
    set.addAll(mediaIds);
    _dirty = true;
    notifyListeners();
  }

  Future<void> removeItemFromAlbum(String albumId, String mediaId) async {
    await GalleryDatabase.instance.removeItemFromAlbum(albumId, mediaId);
    _albumItems[albumId]?.remove(mediaId);
    _dirty = true;
    notifyListeners();
  }

  /// Returns the items for an album. User albums are read from SQLite;
  /// system albums delegate to the media service.
  Future<List<MediaItem>> getAlbumMedia(Album album) async {
    if (album.isAuto) {
      return _mediaService.getMediaByAlbum(album.id);
    }
    final ids = await GalleryDatabase.instance.getAlbumItemIds(album.id);
    return _allMedia.where((m) => ids.contains(m.id)).toList();
  }

  Future<void> hideMedia(String mediaId) async {
    await GalleryDatabase.instance.addHidden(mediaId);
    _hiddenIds.add(mediaId);
    _dirty = true;
    notifyListeners();
  }

  Future<void> unhideMedia(String mediaId) async {
    await GalleryDatabase.instance.removeHidden(mediaId);
    _hiddenIds.remove(mediaId);
    _dirty = true;
    notifyListeners();
  }

  bool isMediaInAlbum(String albumId, String mediaId) =>
      _albumItems[albumId]?.contains(mediaId) ?? false;

  Future<void> toggleHidden() async {
    _showHidden = !_showHidden;
    _dirty = true;
    await _settingsService.setShowHidden(_showHidden);
    notifyListeners();
  }

  void toggleSelection(MediaItem media) {
    if (_selectedMedia.remove(media.id) == null) {
      _selectedMedia[media.id] = media;
    }
    _multiSelectMode = _selectedMedia.isNotEmpty;
    notifyListeners();
  }

  void clearSelection() {
    _selectedMedia.clear();
    _multiSelectMode = false;
    notifyListeners();
  }

  /// Selects every item currently visible with the active album and filters.
  void selectAll() {
    for (final item in filteredMedia) {
      _selectedMedia[item.id] = item;
    }
    _multiSelectMode = _selectedMedia.isNotEmpty;
    notifyListeners();
  }

  Future<bool> moveToTrash(List<String> ids) async {
    final moved = await NativeMediaService.setTrashed(ids, true);
    if (!moved) return false;
    final removed = ids.toSet();
    _allMedia.removeWhere((item) => removed.contains(item.id));
    _selectedMedia.removeWhere((id, _) => removed.contains(id));
    _multiSelectMode = _selectedMedia.isNotEmpty;
    _dirty = true;
    notifyListeners();
    await _mediaService.saveMediaCache(_allMedia);
    await refresh();
    return true;
  }

  Future<MediaDeletionSummary> deleteSelected() async {
    if (_selectedMedia.isEmpty) return const MediaDeletionSummary([]);
    final ids = _selectedMedia.keys.toList();
    final summary = await _mediaService.deleteMedia(ids);
    final succeeded = summary.succeededIds.toSet();
    _allMedia.removeWhere((m) => succeeded.contains(m.id));
    _selectedMedia.removeWhere((id, _) => succeeded.contains(id));
    _multiSelectMode = _selectedMedia.isNotEmpty;
    if (succeeded.isNotEmpty) {
      _dirty = true;
      await _mediaService.saveMediaCache(_allMedia);
    }
    if (summary.failures.isNotEmpty) {
      _lastError = '${summary.failures.length} item(s) could not be deleted.';
    }
    notifyListeners();
    return summary;
  }

  Future<MediaDeletionSummary> deleteMediaById(String id) async {
    final summary = await _mediaService.deleteMedia([id]);
    final succeeded = summary.succeededIds.toSet();
    if (succeeded.isNotEmpty) {
      _allMedia.removeWhere((media) => succeeded.contains(media.id));
      _dirty = true;
      await _mediaService.saveMediaCache(_allMedia);
    }
    if (summary.failures.isNotEmpty) {
      _lastError = 'The selected item could not be deleted.';
    }
    notifyListeners();
    return summary;
  }

  Future<void> _backgroundRefresh(int operation) async {
    if (_backgroundRefreshing) return;
    _backgroundRefreshing = true;
    try {
      final fresh = await _mediaService.getAllMedia();
      if (operation != _mediaOperation) return;
      if (fresh.isEmpty) {
        _lastError =
            'Scan returned no media; keeping the previous library snapshot.';
        notifyListeners();
        return;
      }
      final albums = await _mediaService.getAlbums();
      if (operation != _mediaOperation) return;
      _scanTruncated = _mediaService.lastScanTruncated;
      _allMedia = fresh;
      _albums = albums;
      await _mediaService.saveMediaCache(fresh);
      await _mediaService.saveAlbumCache(albums);
      _dirty = true;
      _lastError = null;
      notifyListeners();
    } catch (e) {
      if (operation == _mediaOperation) {
        _lastError = 'Unable to refresh the media library. Please retry.';
        debugPrint('Background refresh error: $e');
        notifyListeners();
      }
    } finally {
      _backgroundRefreshing = false;
    }
  }

  Future<void> refresh() async {
    if (_loading) return;
    final operation = ++_mediaOperation;
    _loading = true;
    _lastError = null;
    notifyListeners();
    try {
      _fullStorageAccess = _mediaService.hasFullStorageAccess;
      final fresh = await _mediaService.getAllMedia();
      if (operation != _mediaOperation) return;
      if (fresh.isEmpty) {
        _lastError =
            'Scan returned no media; keeping the previous library snapshot.';
        return;
      }
      final albums = await _mediaService.getAlbums();
      if (operation != _mediaOperation) return;
      _scanTruncated = _mediaService.lastScanTruncated;
      _allMedia = fresh;
      _albums = albums;
      await _mediaService.saveMediaCache(fresh);
      await _mediaService.saveAlbumCache(albums);
      _dirty = true;
      _lastError = null;
    } catch (e) {
      if (operation == _mediaOperation) {
        _lastError = 'Unable to refresh the media library. Please retry.';
        debugPrint('Error refreshing media: $e');
      }
    } finally {
      if (operation == _mediaOperation) {
        _loading = false;
        notifyListeners();
      }
    }
  }

  List<Album> _deriveAlbumsFromMedia(List<MediaItem> media) {
    final grouped = <String, List<MediaItem>>{};
    for (final item in media) {
      final id = item.albumId.trim();
      if (id.isEmpty) continue;
      grouped.putIfAbsent(id, () => <MediaItem>[]).add(item);
    }

    return grouped.entries.map((entry) {
      final items = entry.value;
      final id = entry.key;
      final label = id.isEmpty
          ? 'Other'
          : id[0].toUpperCase() + id.substring(1).replaceAll('_', ' ');
      return Album(
        id: id,
        name: label,
        coverPath: items.first.id,
        mediaCount: items.length,
        createdAt: items.first.createdAt,
        isAuto: true,
      );
    }).toList();
  }

  Map<DateTime, List<MediaItem>> get mediaGroupedByDate {
    final groups = <DateTime, List<MediaItem>>{};
    for (final item in filteredMedia) {
      final date = DateTime(
        item.modifiedDate.year,
        item.modifiedDate.month,
        item.modifiedDate.day,
      );
      groups.putIfAbsent(date, () => []).add(item);
    }
    return groups;
  }
}
