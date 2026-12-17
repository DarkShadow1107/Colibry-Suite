import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../models/track_info.dart';
import 'ytdlp_channel.dart';

class YouTubeService {
  YouTubeService(this._channel);

  final YtdlpChannel _channel;
  static const int maxDownloadBytes = 512 * 1024 * 1024;

  static final _videoIdPattern = RegExp(r'^[\w-]{11}$');

  Uri? _parseUri(String raw) {
    final value = raw.trim();
    if (value.isEmpty) return null;
    final candidate = value.contains('://') ? value : 'https://$value';
    final uri = Uri.tryParse(candidate);
    if (uri == null ||
        uri.host.isEmpty ||
        (uri.scheme != 'https' && uri.scheme != 'http') ||
        uri.userInfo.isNotEmpty) {
      return null;
    }
    return uri;
  }

  bool _isYouTubeHost(Uri uri) {
    final host = uri.host.toLowerCase();
    return host == 'youtu.be' ||
        host == 'youtube.com' ||
        host.endsWith('.youtube.com') ||
        host == 'youtube-nocookie.com' ||
        host.endsWith('.youtube-nocookie.com');
  }

  String? _validId(String? value) {
    if (value == null) return null;
    final id = value.trim();
    return _videoIdPattern.hasMatch(id) ? id : null;
  }

  bool isValidYouTubeUrl(String url) =>
      isPlaylist(url) || extractVideoId(url) != null;

  bool isPlaylist(String url) {
    final uri = _parseUri(url);
    if (uri == null || !_isYouTubeHost(uri)) return false;
    final path = uri.path.toLowerCase().replaceFirst(RegExp(r'/$'), '');
    final playlistId = uri.queryParameters['list'];
    return path == '/playlist' && playlistId != null && playlistId.isNotEmpty;
  }

  String? extractVideoId(String url) {
    final uri = _parseUri(url);
    if (uri == null || !_isYouTubeHost(uri)) return null;

    if (uri.host.toLowerCase() == 'youtu.be') {
      return _validId(uri.pathSegments.isEmpty ? null : uri.pathSegments.first);
    }

    final pathSegments = uri.pathSegments;
    final path = uri.path.toLowerCase();
    if (path == '/watch' || path == '/watch/') {
      return _validId(uri.queryParameters['v']);
    }

    if (pathSegments.length >= 2) {
      final kind = pathSegments.first.toLowerCase();
      if (kind == 'embed' ||
          kind == 'v' ||
          kind == 'shorts' ||
          kind == 'live') {
        return _validId(pathSegments[1]);
      }
    }
    return null;
  }

  String? extractPlaylistId(String url) {
    final uri = _parseUri(url);
    if (uri == null || !_isYouTubeHost(uri) || !isPlaylist(url)) return null;
    return uri.queryParameters['list'];
  }

  Future<TrackInfo> getTrackInfo(String url, {String? operationId}) async {
    final trimmedUrl = url.trim();
    debugPrint('[YouTubeService] getTrackInfo: ${_redactedUrl(trimmedUrl)}');
    if (!isValidYouTubeUrl(trimmedUrl) || isPlaylist(trimmedUrl)) {
      debugPrint('[YouTubeService] invalid YouTube URL');
      throw const FormatException('Enter a valid YouTube video link');
    }
    final json = await _getInfoJson(trimmedUrl, operationId: operationId);
    final track = _trackFromJson(json, fallbackUrl: trimmedUrl);
    debugPrint(
      '[YouTubeService] getTrackInfo ok: id=${track.videoId} '
      'title="${track.title}"',
    );
    return track;
  }

  Future<PlaylistInfo> getPlaylistInfo(
    String url, {
    String? operationId,
    void Function(int loaded, int? total)? onProgress,
  }) async {
    final trimmedUrl = url.trim();
    debugPrint('[YouTubeService] getPlaylistInfo: ${_redactedUrl(trimmedUrl)}');
    if (!isPlaylist(trimmedUrl)) {
      throw const FormatException('Enter a valid YouTube playlist link');
    }
    final playlistId = extractPlaylistId(trimmedUrl) ?? 'playlist';
    final items = await _channel.getPlaylist(
      url: trimmedUrl,
      operationId: operationId,
    );
    debugPrint('[YouTubeService] getPlaylistInfo raw items: ${items.length}');
    final tracks = <TrackInfo>[];
    final seenIds = <String>{};
    String? playlistTitle;
    for (var i = 0; i < items.length; i++) {
      try {
        final json = items[i];
        final track = _trackFromJson(json, fallbackUrl: '');
        if (!seenIds.add(track.videoId)) {
          onProgress?.call(i + 1, items.length);
          continue;
        }
        playlistTitle ??= _firstNonEmptyString([
          json['playlist_title'],
          json['playlist'],
        ]);
        tracks.add(track);
        onProgress?.call(i + 1, items.length);
      } catch (e) {
        debugPrint('[YouTubeService] skip malformed entry $i: $e');
      }
    }

    if (tracks.isEmpty) {
      throw const FormatException(
        'The playlist did not contain any playable tracks',
      );
    }

    return PlaylistInfo(
      id: playlistId,
      title: playlistTitle ?? 'Playlist',
      author: 'YouTube',
      thumbnailUrl: tracks.first.thumbnailUrl,
      tracks: tracks,
    );
  }

  /// Downloads the best audio for [url] into [outputDir].
  ///
  /// The native side returns the actual file it wrote. The directory scan is
  /// kept as a fallback for older installs and also rejects stale/empty files.
  Future<String> downloadAudio({
    required String url,
    required String outputDir,
    String? filenameHint,
    String? operationId,
    void Function(double progress)? onProgress,
    int maxBytes = maxDownloadBytes,
  }) async {
    if (extractVideoId(url) == null) {
      throw const FormatException('Enter a valid YouTube video link');
    }
    final dir = Directory(outputDir);
    await dir.create(recursive: true);

    final stem =
        filenameHint ??
        'zenith_audio_${extractVideoId(url) ?? DateTime.now().microsecondsSinceEpoch}';
    final opId =
        operationId ?? 'download_${DateTime.now().microsecondsSinceEpoch}';
    final startedAt = DateTime.now().subtract(const Duration(seconds: 1));
    debugPrint(
      '[YouTubeService] downloadAudio start: outDir="$outputDir" '
      'stem="$stem" operation=$opId',
    );

    final sub = _channel.downloadProgress
        .where((event) => event.operationId == opId)
        .listen(
          (event) {
            onProgress?.call((event.progress / 100).clamp(0.0, 1.0).toDouble());
          },
          onError: (Object e) {
            debugPrint('[YouTubeService] downloadProgress stream error: $e');
          },
        );

    String nativePath = '';
    try {
      nativePath = await _channel
          .download(
            url: url,
            outputPath: outputDir,
            filenameHint: stem,
            operationId: opId,
          )
          .timeout(
            const Duration(minutes: 15),
            onTimeout: () async {
              await _channel.cancelOperation(opId);
              throw TimeoutException('The audio download timed out');
            },
          );
    } catch (e, st) {
      debugPrint('[YouTubeService] download channel call FAILED: $e');
      debugPrint('[YouTubeService] stack: $st');
      rethrow;
    } finally {
      await sub.cancel();
    }

    final returnedFile = File(nativePath);
    if (nativePath.isNotEmpty &&
        await returnedFile.exists() &&
        await _hasAudioBytes(returnedFile)) {
      final size = await returnedFile.length();
      if (size > maxBytes) {
        await _deleteFile(returnedFile);
        throw StateError('The downloaded audio exceeds the 512 MB limit');
      }
      debugPrint(
        '[YouTubeService] downloadAudio OK (native path): '
        '${returnedFile.path} size=${size}B',
      );
      return returnedFile.path;
    }

    final candidates = await _findFreshCandidates(dir, stem, startedAt);
    if (candidates.isEmpty) {
      throw StateError(
        'yt-dlp finished but no non-empty audio file was created in $outputDir',
      );
    }
    candidates.sort((a, b) {
      final aTime = a.statSync().modified;
      final bTime = b.statSync().modified;
      return bTime.compareTo(aTime);
    });
    final picked = candidates.first;
    if (await picked.length() > maxBytes) {
      await _deleteFile(picked);
      throw StateError('The downloaded audio exceeds the 512 MB limit');
    }
    debugPrint(
      '[YouTubeService] downloadAudio OK: ${picked.path} '
      'size=${picked.lengthSync()}B',
    );
    return picked.path;
  }

  Future<bool> _hasAudioBytes(File file) async {
    try {
      return await file.length() > 0;
    } on FileSystemException {
      return false;
    }
  }

  Future<void> _deleteFile(File file) async {
    try {
      if (await file.exists()) await file.delete();
    } catch (error) {
      debugPrint('[YouTubeService] download cleanup failed: $error');
    }
  }

  Future<List<File>> _findFreshCandidates(
    Directory dir,
    String stem,
    DateTime startedAt,
  ) async {
    final prefix = '${dir.path}${Platform.pathSeparator}$stem';
    final files = <File>[];
    try {
      await for (final entity in dir.list(followLinks: false)) {
        if (entity is! File ||
            !entity.path.startsWith(prefix) ||
            entity.path.endsWith('.part')) {
          continue;
        }
        try {
          final stat = await entity.stat();
          if (stat.size > 0 && !stat.modified.isBefore(startedAt)) {
            files.add(entity);
          }
        } on FileSystemException catch (e) {
          debugPrint('[YouTubeService] unable to inspect ${entity.path}: $e');
        }
      }
    } on FileSystemException catch (e) {
      debugPrint('[YouTubeService] unable to scan ${dir.path}: $e');
    }
    return files;
  }

  Future<Map<String, dynamic>> _getInfoJson(
    String url, {
    String? operationId,
  }) async {
    debugPrint('[YouTubeService] _getInfoJson -> channel.getInfo: "$url"');
    final jsonStr = (await _channel.getInfo(
      url: url,
      operationId: operationId,
    )).trim();
    debugPrint(
      '[YouTubeService] _getInfoJson response length: ${jsonStr.length}',
    );
    if (jsonStr.isEmpty) {
      throw StateError('yt-dlp returned no metadata');
    }

    dynamic decoded;
    try {
      decoded = jsonDecode(jsonStr);
    } on FormatException {
      // Some yt-dlp/library versions prepend a diagnostic line. Recover the
      // last valid JSON object instead of rejecting an otherwise good result.
      for (final line in jsonStr.split('\n').reversed) {
        final candidate = line.trim();
        if (!candidate.startsWith('{') || !candidate.endsWith('}')) continue;
        try {
          decoded = jsonDecode(candidate);
          break;
        } on FormatException {
          // Keep looking for a valid JSON line.
        }
      }
    }

    if (decoded is Map) {
      return Map<String, dynamic>.from(decoded);
    }
    final preview = jsonStr.length > 200
        ? '${jsonStr.substring(0, 200)}...'
        : jsonStr;
    throw FormatException(
      'yt-dlp returned malformed metadata. Response: $preview',
    );
  }

  TrackInfo _trackFromJson(
    Map<String, dynamic> json, {
    required String fallbackUrl,
  }) {
    final id =
        (json['id'] ?? json['video_id'] ?? extractVideoId(fallbackUrl))
            ?.toString() ??
        '';
    if (_validId(id) == null) {
      throw const FormatException('yt-dlp response did not include a video id');
    }
    final title =
        _firstNonEmptyString([json['title'], json['fulltitle']]) ?? 'Untitled';
    final author =
        _firstNonEmptyString([
          json['uploader'],
          json['channel'],
          json['uploader_id'],
        ]) ??
        'Unknown';
    final thumb = _pickThumbnail(json);
    final rawUrl = _firstNonEmptyString([
      json['webpage_url'],
      json['original_url'],
    ]);
    final url =
        (rawUrl != null && extractVideoId(rawUrl) == id ? rawUrl : null) ??
        (fallbackUrl.isNotEmpty
            ? fallbackUrl
            : 'https://www.youtube.com/watch?v=$id');
    return TrackInfo(
      videoId: id,
      title: title,
      author: author,
      album: _extractAlbum(title, author),
      duration: _parseDuration(json['duration'] ?? json['duration_string']),
      thumbnailUrl: thumb,
      url: url,
    );
  }

  String? _firstNonEmptyString(Iterable<dynamic> values) {
    for (final value in values) {
      if (value == null) continue;
      final text = value.toString().trim();
      if (text.isNotEmpty) return text;
    }
    return null;
  }

  Duration _parseDuration(dynamic value) {
    if (value is num && value.isFinite) {
      return Duration(
        seconds: value.round().clamp(0, 24 * 60 * 60 * 10).toInt(),
      );
    }
    if (value is String) {
      final seconds = double.tryParse(value);
      if (seconds != null && seconds.isFinite) {
        return Duration(
          seconds: seconds.round().clamp(0, 24 * 60 * 60 * 10).toInt(),
        );
      }
      final parts = value.split(':');
      if (parts.length <= 3) {
        var total = 0;
        for (final part in parts) {
          final parsed = int.tryParse(part);
          if (parsed == null) return Duration.zero;
          total = total * 60 + parsed;
        }
        return Duration(seconds: total.clamp(0, 24 * 60 * 60 * 10).toInt());
      }
    }
    return Duration.zero;
  }

  String _pickThumbnail(Map<String, dynamic> json) {
    final direct = _firstNonEmptyString([json['thumbnail']]);
    if (direct != null) return direct;
    final thumbs = json['thumbnails'];
    if (thumbs is List) {
      for (final item in thumbs.reversed) {
        if (item is Map) {
          final value = _firstNonEmptyString([item['url']]);
          if (value != null) return value;
        }
      }
    }
    return '';
  }

  String _extractAlbum(String title, String author) {
    final parts = title.split(' - ');
    if (parts.length >= 2) {
      return parts.first.trim();
    }
    return author;
  }

  String _redactedUrl(String raw) {
    final uri = Uri.tryParse(raw);
    if (uri == null || uri.host.isEmpty) return '<invalid-url>';
    return '${uri.scheme}://${uri.host}${uri.path}';
  }
}
