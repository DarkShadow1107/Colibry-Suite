import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

enum MediaKind { audio, video, unknown }

class ZenithTrack {
  ZenithTrack({
    required this.filePath,
    this.title,
    this.artist,
    this.album,
    this.coverPath,
    this.duration,
    this.kind = MediaKind.unknown,
    this.isFavorite = false,
  });

  final String filePath;
  String? title;
  String? artist;
  String? album;
  String? coverPath;
  Duration? duration;
  MediaKind kind;
  bool isFavorite;

  String get fileName {
    final uri = Uri.file(filePath);
    if (uri.pathSegments.isEmpty) {
      return filePath;
    }
    return uri.pathSegments.last;
  }

  String get extension {
    final dot = fileName.lastIndexOf('.');
    if (dot < 0 || dot == fileName.length - 1) {
      return '';
    }
    return fileName.substring(dot + 1).toLowerCase();
  }

  String get displayTitle {
    if (title != null && title!.isNotEmpty) {
      return title!;
    }
    return _titleFromFileName();
  }

  String get displaySubtitle {
    if (artist != null && artist!.isNotEmpty) {
      return album != null && album!.isNotEmpty
          ? '$artist  •  $album'
          : artist!;
    }
    return fileName;
  }

  String _titleFromFileName() {
    final name = fileName;
    final lastDot = name.lastIndexOf('.');
    final base = lastDot > 0 ? name.substring(0, lastDot) : name;
    return base.replaceAll('_', ' ').replaceAll('-', ' ').trim();
  }

  String get initials {
    final sanitized = displayTitle
        .replaceAll(RegExp(r'[^A-Za-z0-9]+'), ' ')
        .trim();
    if (sanitized.isEmpty) {
      return 'ZX';
    }
    final parts = sanitized
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) {
      return sanitized
          .substring(0, math.min(2, sanitized.length))
          .toUpperCase();
    }
    if (parts.length == 1) {
      return parts.first
          .substring(0, math.min(2, parts.first.length))
          .toUpperCase();
    }
    return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
  }

  static MediaKind detectKindFromExtension(String ext) {
    const audioExt = {
      'mp3',
      'm4a',
      'aac',
      'flac',
      'ogg',
      'oga',
      'opus',
      'wav',
      'wv',
      'tta',
      'ac3',
      'dts',
      'alac',
      'aiff',
      'aif',
      'mka',
      'amr',
      'awb',
      'wma',
      'mp2',
      'mpga',
      'midi',
      'mid',
    };
    const videoExt = {
      'mp4',
      'm4v',
      'mkv',
      'webm',
      'avi',
      'mov',
      'wmv',
      'flv',
      'mpg',
      'mpeg',
      'mpe',
      '3gp',
      '3g2',
      'ts',
      'm2ts',
      'mts',
      'vob',
      'ogv',
      'rm',
      'rmvb',
      'asf',
      'divx',
      'f4v',
      'qt',
      'hevc',
      'av1',
    };
    final lower = ext.toLowerCase();
    if (audioExt.contains(lower)) return MediaKind.audio;
    if (videoExt.contains(lower)) return MediaKind.video;
    return MediaKind.unknown;
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'filePath': filePath,
    'title': title,
    'artist': artist,
    'album': album,
    'coverPath': coverPath,
    'durationMs': duration?.inMilliseconds,
    'kind': kind.name,
    'isFavorite': isFavorite,
  };

  static ZenithTrack fromJson(Map<String, dynamic> json) {
    final path = json['filePath'] as String? ?? '';
    final kindName = json['kind'] as String?;
    MediaKind kind = MediaKind.unknown;
    if (kindName != null) {
      kind = MediaKind.values.firstWhere(
        (k) => k.name == kindName,
        orElse: () => MediaKind.unknown,
      );
    }
    if (kind == MediaKind.unknown) {
      final dot = path.lastIndexOf('.');
      if (dot >= 0 && dot < path.length - 1) {
        kind = detectKindFromExtension(path.substring(dot + 1));
      }
    }
    final dur = json['durationMs'] as int?;
    return ZenithTrack(
      filePath: path,
      title: json['title'] as String?,
      artist: json['artist'] as String?,
      album: json['album'] as String?,
      coverPath: json['coverPath'] as String?,
      duration: dur != null ? Duration(milliseconds: dur) : null,
      kind: kind,
      isFavorite: json['isFavorite'] as bool? ?? false,
    );
  }

  bool get exists {
    try {
      return File(filePath).existsSync();
    } catch (_) {
      return false;
    }
  }

  @override
  bool operator ==(Object other) =>
      other is ZenithTrack && other.filePath == filePath;

  @override
  int get hashCode => filePath.hashCode;
}

@immutable
class PlaybackState {
  const PlaybackState({
    required this.isPlaying,
    required this.isBuffering,
    required this.isCompleted,
  });

  final bool isPlaying;
  final bool isBuffering;
  final bool isCompleted;

  static const PlaybackState idle = PlaybackState(
    isPlaying: false,
    isBuffering: false,
    isCompleted: false,
  );
}
