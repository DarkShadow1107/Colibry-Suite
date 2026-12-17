import 'dart:io';

import 'id3_reader.dart';
import 'zenith_track.dart';

class MetadataHelper {
  const MetadataHelper._();

  static void enrich(ZenithTrack track) {
    final tags = Id3Reader.read(track.filePath);
    if (tags['title'] != null) track.title ??= tags['title'] as String;
    if (tags['artist'] != null) track.artist ??= tags['artist'] as String;
    if (tags['album'] != null) track.album ??= tags['album'] as String;
    if (tags['durationMs'] != null && track.duration == null) {
      track.duration = Duration(milliseconds: tags['durationMs'] as int);
    }

    if (track.artist == null || track.album == null || track.title == null) {
      _extractFromPath(track);
    }

    if (tags['coverData'] != null && tags['coverData'] is List<int>) {
      final bytes = List<int>.from(tags['coverData'] as List<int>);
      final hash = track.filePath.hashCode.abs();
      final cacheDir = Directory(
        '${Directory.systemTemp.path}${Platform.pathSeparator}zenith_covers',
      );
      if (!cacheDir.existsSync()) cacheDir.createSync(recursive: true);
      final coverFile = File(
        '${cacheDir.path}${Platform.pathSeparator}$hash.jpg',
      );
      coverFile.writeAsBytesSync(bytes);
      track.coverPath = coverFile.path;
    }
    track.coverPath ??= _findCover(track.filePath);
  }

  static void _extractFromPath(ZenithTrack track) {
    try {
      final dir = File(track.filePath).parent;
      final parts = dir.path.split(Platform.pathSeparator);
      if (parts.length >= 2) {
        final albumPart = parts[parts.length - 1];
        if (track.album == null && _isName(albumPart)) {
          track.album = albumPart;
        }
        if (parts.length >= 3) {
          final artistPart = parts[parts.length - 2];
          if (track.artist == null && _isName(artistPart)) {
            track.artist = artistPart;
          }
        }
      }
    } catch (_) {}
  }

  static bool _isName(String s) {
    if (s.isEmpty || s.length > 120) return false;
    return RegExp(r'^[A-Za-z0-9]').hasMatch(s);
  }

  static String? _findCover(String filePath) {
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
}
