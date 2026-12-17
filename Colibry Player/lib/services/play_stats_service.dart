import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../models/zenith_track.dart';

class PlayStat {
  String filePath;
  String title;
  String? artist;
  String? album;
  int playCount;
  int skipCount;
  Duration totalListen;
  DateTime lastPlayed;

  PlayStat({
    required this.filePath,
    required this.title,
    this.artist,
    this.album,
    this.playCount = 0,
    this.skipCount = 0,
    this.totalListen = Duration.zero,
    required this.lastPlayed,
  });

  Map<String, dynamic> toJson() => {
    'filePath': filePath,
    'title': title,
    'artist': artist,
    'album': album,
    'playCount': playCount,
    'skipCount': skipCount,
    'totalListenMs': totalListen.inMilliseconds,
    'lastPlayed': lastPlayed.toIso8601String(),
  };

  factory PlayStat.fromJson(Map<String, dynamic> json) => PlayStat(
    filePath: json['filePath'] as String? ?? '',
    title: json['title'] as String? ?? '',
    artist: json['artist'] as String?,
    album: json['album'] as String?,
    playCount: json['playCount'] as int? ?? 0,
    skipCount: json['skipCount'] as int? ?? 0,
    totalListen: Duration(milliseconds: json['totalListenMs'] as int? ?? 0),
    lastPlayed:
        DateTime.tryParse(json['lastPlayed'] as String? ?? '') ??
        DateTime.fromMillisecondsSinceEpoch(0),
  );
}

/// Tracks play count, listening time, last played timestamp per track.
/// Persists to disk and exposes the data for the home screen.
class PlayStatsService extends ChangeNotifier {
  PlayStatsService();

  static const String _fileName = 'zenith_stats.json';
  static const int _maxRecent = 50;

  final Map<String, PlayStat> _stats = <String, PlayStat>{};
  final List<String> _recent = <String>[];
  Future<void> _persistTail = Future<void>.value();

  List<PlayStat> get all => _stats.values.toList();
  List<PlayStat> get mostPlayed {
    final copy = _stats.values.toList()
      ..sort((a, b) => b.playCount.compareTo(a.playCount));
    return copy.take(20).toList();
  }

  List<PlayStat> get recentlyPlayed {
    final list = _recent.map((p) => _stats[p]).whereType<PlayStat>().toList();
    return list;
  }

  Duration get totalListeningTime {
    var total = Duration.zero;
    for (final s in _stats.values) {
      total += s.totalListen;
    }
    return total;
  }

  int get totalPlayCount {
    var total = 0;
    for (final s in _stats.values) {
      total += s.playCount;
    }
    return total;
  }

  PlayStat? statFor(ZenithTrack track) => _stats[track.filePath];

  /// Returns a "smart playlist" of tracks sorted by the given heuristic.
  List<ZenithTrack> smartPlaylist(
    List<ZenithTrack> all, {
    required String heuristic,
  }) {
    final list = List<ZenithTrack>.from(all);
    switch (heuristic) {
      case 'recently_added':
        list.sort((a, b) => b.filePath.compareTo(a.filePath));
        return list;
      case 'top_rated':
        // Top rated = most played in last 30 days.
        final now = DateTime.now();
        list.sort((a, b) {
          final sa = _stats[a.filePath];
          final sb = _stats[b.filePath];
          if (sa == null && sb == null) return 0;
          if (sa == null) return 1;
          if (sb == null) return -1;
          final recentA = now.difference(sa.lastPlayed).inDays < 30
              ? sa.playCount
              : 0;
          final recentB = now.difference(sb.lastPlayed).inDays < 30
              ? sb.playCount
              : 0;
          return recentB.compareTo(recentA);
        });
        return list;
      case 'never_played':
        return list
            .where((t) => (_stats[t.filePath]?.playCount ?? 0) == 0)
            .toList();
      case 'favorites':
        return list.where((t) => t.isFavorite).toList();
      case 'most_played':
        list.sort((a, b) {
          final sa = _stats[a.filePath]?.playCount ?? 0;
          final sb = _stats[b.filePath]?.playCount ?? 0;
          return sb.compareTo(sa);
        });
        return list;
      default:
        return list;
    }
  }

  void recordPlay(ZenithTrack track) {
    final stat = _stats.putIfAbsent(
      track.filePath,
      () => PlayStat(
        filePath: track.filePath,
        title: track.displayTitle,
        artist: track.artist,
        album: track.album,
        lastPlayed: DateTime.now(),
      ),
    );
    stat.title = track.displayTitle;
    stat.artist = track.artist;
    stat.album = track.album;
    stat.playCount += 1;
    stat.lastPlayed = DateTime.now();
    _recent.remove(track.filePath);
    _recent.insert(0, track.filePath);
    if (_recent.length > _maxRecent) {
      _recent.removeRange(_maxRecent, _recent.length);
    }
    notifyListeners();
    unawaited(persist());
  }

  void recordListen(ZenithTrack track, Duration delta) {
    if (delta <= Duration.zero) return;
    final stat = _stats.putIfAbsent(
      track.filePath,
      () => PlayStat(
        filePath: track.filePath,
        title: track.displayTitle,
        artist: track.artist,
        album: track.album,
        lastPlayed: DateTime.now(),
      ),
    );
    stat.totalListen += delta;
    notifyListeners();
    unawaited(persist());
  }

  void recordSkip(ZenithTrack track) {
    final stat = _stats.putIfAbsent(
      track.filePath,
      () => PlayStat(
        filePath: track.filePath,
        title: track.displayTitle,
        artist: track.artist,
        album: track.album,
        lastPlayed: DateTime.now(),
      ),
    );
    stat.skipCount += 1;
    notifyListeners();
    unawaited(persist());
  }

  void clear() {
    _stats.clear();
    _recent.clear();
    notifyListeners();
    unawaited(persist());
  }

  Future<void> load() async {
    try {
      final file = await _statsFile();
      if (!await file.exists()) {
        notifyListeners();
        return;
      }
      final raw = await file.readAsString();
      if (raw.trim().isEmpty) {
        notifyListeners();
        return;
      }
      final decoded = json.decode(raw) as Map<String, dynamic>;
      final list = <PlayStat>[];
      for (final entry in decoded['stats'] as List<dynamic>? ?? const []) {
        if (entry is! Map) continue;
        try {
          final stat = PlayStat.fromJson(Map<String, dynamic>.from(entry));
          if (stat.filePath.isNotEmpty && File(stat.filePath).existsSync()) {
            list.add(stat);
          }
        } catch (_) {}
      }
      _stats.clear();
      for (final s in list) {
        _stats[s.filePath] = s;
      }
      _recent
        ..clear()
        ..addAll(
          (decoded['recent'] as List<dynamic>?)
                  ?.whereType<String>()
                  .where((path) => _stats.containsKey(path))
                  .toSet() ??
              const <String>{},
        )
        ..removeRange(
          _maxRecent.clamp(0, _recent.length).toInt(),
          _recent.length,
        );
    } catch (error) {
      debugPrint('PlayStatsService.load failed: $error');
    }
    notifyListeners();
  }

  Future<void> persist() async {
    final result = _persistTail.then<void>((_) async {
      try {
        final file = await _statsFile();
        final payload = <String, dynamic>{
          'stats': _stats.values.map((s) => s.toJson()).toList(),
          'recent': _recent,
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
        debugPrint('PlayStatsService.persist failed: $error');
      }
    });
    _persistTail = result.then<void>(
      (_) {},
      onError: (Object error, StackTrace stack) {
        debugPrint('PlayStatsService.persist queue failed: $error\n$stack');
      },
    );
    await result;
  }

  Future<File> _statsFile() async {
    final dir = await getApplicationSupportDirectory();
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return File('${dir.path}${Platform.pathSeparator}$_fileName');
  }
}
