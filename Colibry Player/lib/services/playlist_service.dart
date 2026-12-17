import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

class Playlist {
  String name;
  final List<String> _trackPaths;
  List<String> get trackPaths => List.unmodifiable(_trackPaths);

  Playlist({required this.name, List<String>? trackPaths})
    : _trackPaths = trackPaths ?? [];

  int get count => _trackPaths.length;

  void addTrack(String path) {
    final trimmed = path.trim();
    if (trimmed.isEmpty ||
        _trackPaths.length >= PlaylistService._maxTracksPerPlaylist) {
      return;
    }
    if (!_trackPaths.contains(trimmed)) _trackPaths.add(trimmed);
  }

  void removeTrack(String path) {
    _trackPaths.remove(path);
  }

  Map<String, dynamic> toJson() => {'name': name, 'tracks': _trackPaths};

  factory Playlist.fromJson(Map<String, dynamic> json) => Playlist(
    name: json['name'] as String? ?? 'New Playlist',
    trackPaths: (json['tracks'] as List<dynamic>?)?.cast<String>() ?? [],
  );
}

class PlaylistService extends ChangeNotifier {
  PlaylistService();

  static const String _fileName = 'zenith_playlists.json';
  static const int _maxPlaylists = 500;
  static const int _maxTracksPerPlaylist = 10000;
  final List<Playlist> _playlists = [];
  Future<void> _persistTail = Future<void>.value();

  List<Playlist> get playlists => List.unmodifiable(_playlists);

  Future<void> load() async {
    try {
      final file = await _playlistFile();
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
      if (decoded is! List) {
        throw const FormatException('Invalid playlist data');
      }
      var removedStale = false;
      final list = <Playlist>[];
      for (final entry in decoded.take(_maxPlaylists)) {
        if (entry is! Map) continue;
        try {
          final playlist = Playlist.fromJson(Map<String, dynamic>.from(entry));
          final validPaths = playlist.trackPaths
              .where(_usableTrackPath)
              .map((path) => path.trim())
              .toSet()
              .take(_maxTracksPerPlaylist)
              .toList();
          if (validPaths.length != playlist.trackPaths.length) {
            removedStale = true;
          }
          list.add(Playlist(name: playlist.name, trackPaths: validPaths));
        } catch (_) {
          removedStale = true;
        }
      }
      _playlists
        ..clear()
        ..addAll(list);
      if (removedStale) unawaited(_persist());
    } catch (error) {
      debugPrint('PlaylistService.load failed: $error');
    }
    notifyListeners();
  }

  Future<void> _persist() async {
    final result = _persistTail.then<void>((_) async {
      try {
        final file = await _playlistFile();
        final payload = json.encode(
          _playlists.map((playlist) => playlist.toJson()).toList(),
        );
        final tmp = File(
          '${file.path}.${DateTime.now().microsecondsSinceEpoch}.tmp',
        );
        try {
          await tmp.writeAsString(payload, flush: true);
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
        debugPrint('PlaylistService.persist failed: $error');
      }
    });
    _persistTail = result.then<void>(
      (_) {},
      onError: (Object error, StackTrace stack) {
        debugPrint('PlaylistService.persist queue failed: $error\n$stack');
      },
    );
    await result;
  }

  bool _usableTrackPath(String path) {
    final trimmed = path.trim();
    if (trimmed.isEmpty) return false;
    final uri = Uri.tryParse(trimmed);
    if (uri != null && uri.hasScheme && uri.scheme != 'file') {
      return const {
        'http',
        'https',
        'rtmp',
        'rtmps',
        'rtsp',
      }.contains(uri.scheme.toLowerCase());
    }
    final localPath = uri != null && uri.scheme == 'file'
        ? uri.toFilePath()
        : trimmed;
    return File(localPath).existsSync();
  }

  Future<File> _playlistFile() async {
    final dir = await getApplicationSupportDirectory();
    if (!await dir.exists()) await dir.create(recursive: true);
    return File('${dir.path}${Platform.pathSeparator}$_fileName');
  }

  void create(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty || _playlists.length >= _maxPlaylists) return;
    if (_playlists.any((p) => p.name == trimmed)) return;
    _playlists.add(Playlist(name: trimmed));
    notifyListeners();
    unawaited(_persist());
  }

  void rename(int index, String newName) {
    if (index < 0 || index >= _playlists.length) return;
    final trimmed = newName.trim();
    if (trimmed.isEmpty ||
        (_playlists.any((p) => p.name == trimmed) &&
            _playlists[index].name != trimmed)) {
      return;
    }
    _playlists[index].name = trimmed;
    notifyListeners();
    unawaited(_persist());
  }

  void delete(int index) {
    if (index < 0 || index >= _playlists.length) return;
    _playlists.removeAt(index);
    notifyListeners();
    unawaited(_persist());
  }

  void addTrackToPlaylist(int playlistIndex, String trackPath) {
    if (playlistIndex < 0 || playlistIndex >= _playlists.length) return;
    _playlists[playlistIndex].addTrack(trackPath);
    notifyListeners();
    unawaited(_persist());
  }

  void removeTrackFromPlaylist(int playlistIndex, String trackPath) {
    if (playlistIndex < 0 || playlistIndex >= _playlists.length) return;
    _playlists[playlistIndex].removeTrack(trackPath);
    notifyListeners();
    unawaited(_persist());
  }

  bool isTrackInPlaylist(int playlistIndex, String path) {
    if (playlistIndex < 0 || playlistIndex >= _playlists.length) return false;
    return _playlists[playlistIndex].trackPaths.contains(path);
  }
}
