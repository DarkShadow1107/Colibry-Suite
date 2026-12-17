import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../models/app_settings.dart';
import '../models/id3_reader.dart';
import '../models/zenith_track.dart';

class LibraryService extends ChangeNotifier {
  LibraryService();

  static const String _fileName = 'zenith_library.json';
  static const int _maxTracks = 10000;
  final List<ZenithTrack> _tracks = <ZenithTrack>[];
  String _search = '';
  LibrarySort _sort = LibrarySort.dateAdded;
  bool _persistEnabled = true;
  Future<void> _persistTail = Future<void>.value();
  int _metadataGeneration = 0;

  List<ZenithTrack> get favorites =>
      _tracks.where((t) => t.isFavorite).toList();

  List<ZenithTrack> get tracks => List.unmodifiable(_tracks);
  String get search => _search;
  LibrarySort get sort => _sort;

  bool get persistEnabled => _persistEnabled;

  void setPersistenceEnabled(bool enabled) {
    _persistEnabled = enabled;
  }

  List<ZenithTrack> get visibleTracks {
    final filtered = _search.isEmpty
        ? _tracks.toList()
        : _tracks
              .where(
                (t) =>
                    t.displayTitle.toLowerCase().contains(
                      _search.toLowerCase(),
                    ) ||
                    (t.artist?.toLowerCase().contains(_search.toLowerCase()) ??
                        false) ||
                    t.fileName.toLowerCase().contains(_search.toLowerCase()),
              )
              .toList();
    filtered.sort(_compareTracks);
    return List.unmodifiable(filtered);
  }

  List<AlbumInfo> get albums {
    final map = <String, List<ZenithTrack>>{};
    for (final t in _tracks) {
      final key = t.album ?? 'Unknown Album';
      map.putIfAbsent(key, () => []).add(t);
    }
    return map.entries
        .map(
          (e) => AlbumInfo(
            name: e.key,
            tracks: e.value,
            artist: e.value.first.artist,
            coverPath: e.value.first.coverPath,
            count: e.value.length,
          ),
        )
        .toList()
      ..sort((a, b) => a.name.compareTo(b.name));
  }

  List<ArtistInfo> get artists {
    final map = <String, List<ZenithTrack>>{};
    for (final t in _tracks) {
      final key = t.artist ?? 'Unknown Artist';
      map.putIfAbsent(key, () => []).add(t);
    }
    return map.entries
        .map(
          (e) => ArtistInfo(
            name: e.key,
            tracks: e.value,
            albums: _albumsForTracks(e.value),
            coverPath: e.value.first.coverPath,
            count: e.value.length,
          ),
        )
        .toList()
      ..sort((a, b) => a.name.compareTo(b.name));
  }

  List<FolderInfo> get folders {
    final map = <String, List<ZenithTrack>>{};
    for (final t in _tracks) {
      try {
        final parent = File(t.filePath).parent.path;
        map.putIfAbsent(parent, () => []).add(t);
      } catch (_) {}
    }
    return map.entries
        .map(
          (e) =>
              FolderInfo(path: e.key, tracks: e.value, count: e.value.length),
        )
        .toList()
      ..sort((a, b) => a.path.compareTo(b.path));
  }

  void toggleFavorite(ZenithTrack track) {
    final idx = _tracks.indexOf(track);
    if (idx < 0) return;
    _tracks[idx].isFavorite = !_tracks[idx].isFavorite;
    notifyListeners();
    unawaited(persist());
  }

  List<AlbumInfo> _albumsForTracks(List<ZenithTrack> trackList) {
    final map = <String, List<ZenithTrack>>{};
    for (final t in trackList) {
      final key = t.album ?? 'Unknown Album';
      map.putIfAbsent(key, () => []).add(t);
    }
    return map.entries
        .map(
          (e) => AlbumInfo(
            name: e.key,
            tracks: e.value,
            artist: e.value.first.artist,
            coverPath: e.value.first.coverPath,
            count: e.value.length,
          ),
        )
        .toList()
      ..sort((a, b) => a.name.compareTo(b.name));
  }

  int indexOf(ZenithTrack track) => _tracks.indexOf(track);

  void setSort(LibrarySort sort) {
    _sort = sort;
    notifyListeners();
    unawaited(persist());
  }

  void setSearch(String value) {
    _search = value.trim();
    notifyListeners();
  }

  Future<void> load({required bool persistEnabled}) async {
    _persistEnabled = persistEnabled;
    if (!persistEnabled) {
      notifyListeners();
      return;
    }
    try {
      final file = await _libraryFile();
      if (!await file.exists()) {
        notifyListeners();
        return;
      }
      final raw = await file.readAsString();
      if (raw.trim().isEmpty) {
        notifyListeners();
        return;
      }
      final decoded = json.decode(raw);
      if (decoded is! Map) throw const FormatException('Invalid library data');
      final list = <ZenithTrack>[];
      final seenPaths = <String>{};
      var removedStale = false;
      for (final entry
          in (decoded['tracks'] as List<dynamic>? ?? const []).take(
            _maxTracks,
          )) {
        if (entry is! Map) continue;
        try {
          final track = ZenithTrack.fromJson(Map<String, dynamic>.from(entry));
          if (track.filePath.isEmpty ||
              !seenPaths.add(track.filePath) ||
              !File(track.filePath).existsSync()) {
            removedStale = true;
            continue;
          }
          if (track.coverPath != null && !File(track.coverPath!).existsSync()) {
            track.coverPath = null;
            removedStale = true;
          }
          list.add(track);
        } catch (_) {
          removedStale = true;
        }
      }
      _tracks
        ..clear()
        ..addAll(list);
      final sortName = decoded['sort'] as String?;
      if (sortName != null) {
        _sort = LibrarySort.values.firstWhere(
          (s) => s.name == sortName,
          orElse: () => LibrarySort.dateAdded,
        );
      }
      if (removedStale) unawaited(persist());
    } catch (error) {
      debugPrint('LibraryService.load failed: $error');
    }
    notifyListeners();
  }

  /// Re-parse ID3 tags for tracks that have a missing title, artist, or album.
  /// Uses [compute] to avoid blocking the UI thread.
  Future<void> refreshMetadata({
    void Function(int done, int total)? onProgress,
  }) async {
    final generation = ++_metadataGeneration;
    final missing = _tracks
        .where(
          (t) =>
              t.title == null ||
              t.artist == null ||
              t.album == null ||
              t.coverPath == null ||
              !File(t.coverPath!).existsSync(),
        )
        .toList();
    if (missing.isEmpty) return;
    final total = missing.length;
    int done = 0;
    const batch = 16;
    final coverDirectory = await _coverCacheDirectory();
    for (int i = 0; i < missing.length; i += batch) {
      final chunk = missing.sublist(i, _mathMin(i + batch, missing.length));
      final paths = chunk.map((t) => t.filePath).toList();
      List<Map<String, dynamic>> results;
      try {
        results = await compute(_parseBatch, <Object>[
          paths,
          coverDirectory.path,
        ]);
      } catch (_) {
        results = paths.map((_) => <String, dynamic>{}).toList();
      }
      if (generation != _metadataGeneration) return;
      for (int j = 0; j < chunk.length; j++) {
        final track = chunk[j];
        final tags = results[j];
        if (tags['title'] != null) track.title ??= tags['title'] as String;
        if (tags['artist'] != null) track.artist ??= tags['artist'] as String;
        if (tags['album'] != null) track.album ??= tags['album'] as String;
        if (track.coverPath == null) {
          if (tags['coverPath'] != null) {
            track.coverPath = tags['coverPath'] as String?;
          } else {
            track.coverPath ??= findCover(track.filePath);
          }
        }
        if (track.duration == null && tags['durationMs'] != null) {
          track.duration = Duration(milliseconds: tags['durationMs'] as int);
        }
        done++;
      }
      onProgress?.call(done, total);
    }
    notifyListeners();
    unawaited(persist());
  }

  void cancelMetadataRefresh() {
    _metadataGeneration++;
  }

  Future<void> persist() async {
    if (!_persistEnabled) return;
    final result = _persistTail.then<void>((_) async {
      if (!_persistEnabled) return;
      try {
        final file = await _libraryFile();
        final payload = <String, dynamic>{
          'sort': _sort.name,
          'tracks': _tracks.map((t) => t.toJson()).toList(),
        };
        final tmp = File(
          '${file.path}.${DateTime.now().microsecondsSinceEpoch}.tmp',
        );
        try {
          await tmp.writeAsString(json.encode(payload), flush: true);
          try {
            await tmp.rename(file.path);
          } catch (_) {
            if (await file.exists()) await file.delete();
            await tmp.rename(file.path);
          }
        } finally {
          if (await tmp.exists()) {
            try {
              await tmp.delete();
            } catch (_) {}
          }
        }
      } catch (error) {
        debugPrint('LibraryService.persist failed: $error');
      }
    });
    _persistTail = result.then<void>(
      (_) {},
      onError: (Object error, StackTrace stack) {
        debugPrint('LibraryService.persist queue failed: $error\n$stack');
      },
    );
    await result;
  }

  Future<File> _libraryFile() async {
    final dir = await getApplicationSupportDirectory();
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return File('${dir.path}${Platform.pathSeparator}$_fileName');
  }

  Future<Directory> _coverCacheDirectory() async {
    final root = await getApplicationSupportDirectory();
    final directory = Directory(
      '${root.path}${Platform.pathSeparator}zenith_covers',
    );
    if (!await directory.exists()) await directory.create(recursive: true);
    return directory;
  }

  Future<void> addTracks(List<ZenithTrack> tracks) async {
    final next = <ZenithTrack>[];
    final seen = <String>{..._tracks.map((track) => track.filePath)};
    var replacedExisting = false;
    for (final track in tracks) {
      if (track.filePath.isEmpty) continue;
      if (!seen.add(track.filePath)) {
        final existing = _tracks.indexWhere(
          (item) => item.filePath == track.filePath,
        );
        if (existing >= 0) {
          _tracks[existing] = track;
          replacedExisting = true;
        }
        continue;
      }
      final kind = track.kind == MediaKind.unknown
          ? ZenithTrack.detectKindFromExtension(track.extension)
          : track.kind;
      track.kind = kind;
      next.add(track);
    }
    if (next.isEmpty) {
      if (replacedExisting) {
        notifyListeners();
        unawaited(persist());
      }
      return;
    }
    for (final track in next) {
      _tracks.add(track);
    }
    notifyListeners();
    unawaited(persist());
  }

  void removeAt(int index) {
    if (index < 0 || index >= _tracks.length) return;
    _tracks.removeAt(index);
    notifyListeners();
    unawaited(persist());
  }

  void clear() {
    _tracks.clear();
    notifyListeners();
    unawaited(persist());
  }

  void reorder(int oldIndex, int newIndex) {
    if (oldIndex < 0 || oldIndex >= _tracks.length) return;
    final adjusted = newIndex > oldIndex ? newIndex - 1 : newIndex;
    final track = _tracks.removeAt(oldIndex);
    final target = adjusted.clamp(0, _tracks.length);
    _tracks.insert(target, track);
    notifyListeners();
    unawaited(persist());
  }

  void moveTrack(ZenithTrack track, int newIndex) {
    final oldIndex = _tracks.indexOf(track);
    if (oldIndex < 0) return;
    final adjusted = newIndex > oldIndex ? newIndex - 1 : newIndex;
    final moved = _tracks.removeAt(oldIndex);
    final target = adjusted.clamp(0, _tracks.length);
    _tracks.insert(target, moved);
    notifyListeners();
    unawaited(persist());
  }

  void requestRebuild() {
    notifyListeners();
    unawaited(persist());
  }

  void replaceAll(List<ZenithTrack> tracks) {
    final seen = <String>{};
    _tracks
      ..clear()
      ..addAll(
        tracks
            .where(
              (track) => track.filePath.isNotEmpty && seen.add(track.filePath),
            )
            .take(_maxTracks),
      );
    notifyListeners();
    unawaited(persist());
  }

  int _compareTracks(ZenithTrack a, ZenithTrack b) {
    switch (_sort) {
      case LibrarySort.title:
        return a.displayTitle.toLowerCase().compareTo(
          b.displayTitle.toLowerCase(),
        );
      case LibrarySort.artist:
        final av = a.artist?.toLowerCase() ?? '';
        final bv = b.artist?.toLowerCase() ?? '';
        final c = av.compareTo(bv);
        if (c != 0) return c;
        return a.displayTitle.toLowerCase().compareTo(
          b.displayTitle.toLowerCase(),
        );
      case LibrarySort.duration:
        final ad = a.duration?.inSeconds ?? 0;
        final bd = b.duration?.inSeconds ?? 0;
        return ad.compareTo(bd);
      case LibrarySort.dateAdded:
        return 0;
    }
  }
}

int _mathMin(int a, int b) => a < b ? a : b;

/// Top-level function used by `compute` to parse ID3 tags in an isolate.
List<Map<String, dynamic>> _parseBatch(List<Object> args) {
  final filePaths = (args[0] as List<Object>).cast<String>();
  final coverDirectory = args[1] as String;
  final out = <Map<String, dynamic>>[];
  for (final p in filePaths) {
    final tags = Id3Reader.read(p);
    String? coverPath;
    if (tags['coverData'] is List<int> &&
        (tags['coverData'] as List<int>).length <= 8 * 1024 * 1024) {
      try {
        final bytes = List<int>.from(tags['coverData'] as List<int>);
        final hash = _stableCoverHash(p);
        final cacheDir = Directory(coverDirectory);
        if (!cacheDir.existsSync()) cacheDir.createSync(recursive: true);
        final coverFile = File(
          '${cacheDir.path}${Platform.pathSeparator}cover_$hash.jpg',
        );
        final temporary = File(
          '${coverFile.path}.${DateTime.now().microsecondsSinceEpoch}.tmp',
        );
        temporary.writeAsBytesSync(bytes, flush: true);
        try {
          temporary.renameSync(coverFile.path);
        } catch (_) {
          if (coverFile.existsSync()) coverFile.deleteSync();
          temporary.renameSync(coverFile.path);
        }
        coverPath = coverFile.path;
      } catch (_) {}
    }
    out.add({
      'title': tags['title'],
      'artist': tags['artist'],
      'album': tags['album'],
      'durationMs': tags['durationMs'],
      'coverPath': coverPath,
    });
  }
  return out;
}

String _stableCoverHash(String value) {
  var hash = 2166136261;
  for (final unit in value.codeUnits) {
    hash ^= unit;
    hash = (hash * 16777619) & 0xFFFFFFFF;
  }
  return hash.toRadixString(16);
}

/// Top-level helper that mirrors MetadataHelper._findCover - runnable in an isolate.
String? findCover(String filePath) {
  try {
    final dir = File(filePath).parent;
    if (!Directory(dir.path).existsSync()) return null;
    const names = [
      'cover.jpg',
      'cover.png',
      'cover.jpeg',
      'folder.jpg',
      'folder.png',
      'albumart.jpg',
      'AlbumArt.jpg',
      'front.jpg',
      'front.png',
    ];
    for (final name in names) {
      final candidate = '${dir.path}${Platform.pathSeparator}$name';
      if (File(candidate).existsSync()) return candidate;
    }
    final dirEntries = Directory(dir.path).listSync();
    for (final entry in dirEntries) {
      if (entry is File) {
        final ext = entry.path.split('.').last.toLowerCase();
        if (ext == 'jpg' || ext == 'jpeg' || ext == 'png') {
          if (entry.path.toLowerCase().contains('cover') ||
              entry.path.toLowerCase().contains('album') ||
              entry.path.toLowerCase().contains('folder') ||
              entry.path.toLowerCase().contains('front')) {
            return entry.path;
          }
        }
      }
    }
    for (final entry in dirEntries) {
      if (entry is File) {
        final ext = entry.path.split('.').last.toLowerCase();
        if (ext == 'jpg' || ext == 'jpeg' || ext == 'png') {
          return entry.path;
        }
      }
    }
  } catch (_) {}
  return null;
}

class AlbumInfo {
  final String name;
  final List<ZenithTrack> tracks;
  final String? artist;
  final String? coverPath;
  final int count;

  const AlbumInfo({
    required this.name,
    required this.tracks,
    this.artist,
    this.coverPath,
    required this.count,
  });
}

class ArtistInfo {
  final String name;
  final List<ZenithTrack> tracks;
  final List<AlbumInfo> albums;
  final String? coverPath;
  final int count;

  const ArtistInfo({
    required this.name,
    required this.tracks,
    this.albums = const <AlbumInfo>[],
    this.coverPath,
    required this.count,
  });
}

class FolderInfo {
  final String path;
  final List<ZenithTrack> tracks;
  final int count;

  const FolderInfo({
    required this.path,
    required this.tracks,
    required this.count,
  });

  String get displayName {
    final parts = path.split(Platform.pathSeparator);
    return parts.lastWhere((p) => p.isNotEmpty, orElse: () => path);
  }
}
