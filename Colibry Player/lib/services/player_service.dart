import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:media_kit/media_kit.dart';
import 'package:path_provider/path_provider.dart';

import '../models/app_settings.dart';
import '../models/zenith_track.dart';
import 'notification_service.dart';
import 'play_stats_service.dart';
import 'sleep_timer_service.dart';

/// High-frequency playback values used by progress-only widgets.
///
/// PlayerService deliberately keeps these updates separate from its normal
/// ChangeNotifier notifications. Position events are frequent and rebuilding
/// the whole library shell for every one of them makes controls feel laggy.
class PlaybackProgress {
  const PlaybackProgress({
    required this.position,
    required this.duration,
    required this.isPlaying,
    required this.isBuffering,
  });

  final Duration position;
  final Duration duration;
  final bool isPlaying;
  final bool isBuffering;

  double get fraction {
    if (duration <= Duration.zero) return 0.0;
    return (position.inMicroseconds / duration.inMicroseconds)
        .clamp(0.0, 1.0)
        .toDouble();
  }

  @override
  bool operator ==(Object other) {
    return other is PlaybackProgress &&
        other.position == position &&
        other.duration == duration &&
        other.isPlaying == isPlaying &&
        other.isBuffering == isBuffering;
  }

  @override
  int get hashCode => Object.hash(position, duration, isPlaying, isBuffering);
}

class PlayerService extends ChangeNotifier {
  PlayerService({PlayStatsService? statsService, SleepTimerService? sleepTimer})
    : _player = Player(),
      _statsService = statsService,
      _sleepTimer = sleepTimer ?? SleepTimerService() {
    _wireStreams();
    NotificationService.onPlayPause = () => togglePlay();
    NotificationService.onPrev = () => skipPrevious();
    NotificationService.onNext = () => skipNext();
    NotificationService.onStop = () {
      stop();
    };
  }

  final Player _player;
  final List<ZenithTrack> _queue = <ZenithTrack>[];
  final PlayStatsService? _statsService;
  final SleepTimerService _sleepTimer;
  final ValueNotifier<PlaybackProgress> _progressNotifier =
      ValueNotifier<PlaybackProgress>(
        const PlaybackProgress(
          position: Duration.zero,
          duration: Duration.zero,
          isPlaying: false,
          isBuffering: false,
        ),
      );
  final List<StreamSubscription<dynamic>> _streamSubscriptions =
      <StreamSubscription<dynamic>>[];
  final math.Random _random = math.Random();
  Future<void> _commandTail = Future<void>.value();
  Future<void> _bookmarkPersistTail = Future<void>.value();
  Timer? _progressPublishTimer;
  DateTime? _lastProgressPublishAt;
  bool _disposed = false;

  int _index = -1;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  bool _isPlaying = false;
  bool _isBuffering = false;
  bool _isCompleted = false;
  bool _suppressAutoAdvance = false;
  double _volume = 1.0;
  double _speed = 1.0;
  bool _shuffleEnabled = false;
  LoopModeOption _loopMode = LoopModeOption.off;
  String? _lastError;
  ZenithTrack? _current;
  int _audioBitrate = 0;
  bool _autoPlayNext = true;
  bool _queueFollowsLibrary = false;

  static const int maxQueueTracks = 10000;

  // Bookmarks (saved positions per track path).
  final Map<String, Duration> _bookmarks = <String, Duration>{};
  Map<String, Duration> get bookmarks => Map.unmodifiable(_bookmarks);

  // Playback tracking
  DateTime? _trackingStartedAt;
  ZenithTrack? _trackingTrack;
  Duration _accumulatedListen = Duration.zero;
  Duration? _lastListenPosition;
  bool _hasRecordedCurrent = false;
  int _seekRequestId = 0;
  Duration? _pendingSeekPosition;

  // Shuffle uses a bag so repeated taps do not keep selecting the same item.
  final List<int> _shuffleBag = <int>[];
  final List<int> _shuffleHistory = <int>[];

  // Available media tracks (audio / subtitle / video) reported by libmpv.
  Tracks _tracks = const Tracks();
  Track _activeTrack = const Track();

  // Auto-play similar queue.
  List<ZenithTrack> _autoSimilarQueue = <ZenithTrack>[];

  // Audio filter chain applied via libmpv af options.
  String _afFilter = '';

  ZenithTrack? get currentTrack => _current;
  Duration get position => _position;
  Duration get duration => _duration;
  bool get isPlaying => _isPlaying;
  bool get isBuffering => _isBuffering;
  bool get isCompleted => _isCompleted;
  bool get autoPlayNext => _autoPlayNext;
  double get volume => _volume;
  double get speed => _speed;
  bool get shuffleEnabled => _shuffleEnabled;
  LoopModeOption get loopMode => _loopMode;
  int get index => _index;
  List<ZenithTrack> get queue => List.unmodifiable(_queue);
  String? get lastError => _lastError;
  bool get hasQueue => _queue.isNotEmpty;
  bool get isVideo => _current?.kind == MediaKind.video;
  int get audioBitrate => _audioBitrate;
  Player get raw => _player;
  SleepTimerService get sleepTimer => _sleepTimer;
  String get afFilter => _afFilter;
  ValueListenable<PlaybackProgress> get progressListenable => _progressNotifier;

  Tracks get tracks => _tracks;
  Track get activeTrack => _activeTrack;

  Future<void> loadBookmarks() async {
    try {
      final file = await _bookmarkFile();
      if (!await file.exists()) return;
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is! Map ||
          decoded['version'] != 1 ||
          decoded['bookmarks'] is! Map) {
        return;
      }
      final loaded = <String, Duration>{};
      for (final entry in (decoded['bookmarks'] as Map).entries) {
        final path = entry.key.toString();
        final milliseconds = entry.value is num
            ? (entry.value as num).toInt()
            : int.tryParse(entry.value.toString());
        if (path.isNotEmpty && milliseconds != null && milliseconds > 0) {
          loaded[path] = Duration(milliseconds: milliseconds);
        }
      }
      _bookmarks
        ..clear()
        ..addAll(loaded);
    } catch (error) {
      debugPrint('PlayerService.loadBookmarks failed: $error');
    }
  }

  Future<void> _persistBookmarks() async {
    final result = _bookmarkPersistTail.then<void>((_) async {
      try {
        final file = await _bookmarkFile();
        final payload = jsonEncode({
          'version': 1,
          'bookmarks': _bookmarks.map(
            (path, position) => MapEntry(path, position.inMilliseconds),
          ),
        });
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
        debugPrint('PlayerService.persistBookmarks failed: $error');
      }
    });
    _bookmarkPersistTail = result.then<void>(
      (_) {},
      onError: (Object error, StackTrace stack) {
        debugPrint('PlayerService.bookmark queue failed: $error\n$stack');
      },
    );
    await result;
  }

  Future<File> _bookmarkFile() async {
    final dir = await getApplicationSupportDirectory();
    if (!await dir.exists()) await dir.create(recursive: true);
    return File('${dir.path}${Platform.pathSeparator}zenith_bookmarks.json');
  }

  Duration bookmarkFor(ZenithTrack? track) => track == null
      ? Duration.zero
      : (_bookmarks[track.filePath] ?? Duration.zero);

  /// Serialize operations that change native playback state. Native player
  /// commands are asynchronous; without this, a quick sequence such as
  /// open -> skip -> pause can complete out of order on slower devices.
  Future<void> _runSerialized(Future<void> Function() operation) {
    if (_disposed) return Future<void>.value();
    final result = _commandTail.then((_) async { if (!_disposed) await operation(); });
    _commandTail = result.then<void>(
      (_) {},
      onError: (Object error, StackTrace stack) {
        debugPrint('PlayerService command failed: $error\n$stack');
      },
    );
    return result;
  }

  int _safeIndex(int value, int length) {
    if (length <= 0) return -1;
    if (value < 0) return 0;
    if (value >= length) return length - 1;
    return value;
  }

  List<ZenithTrack> _normalizeQueue(Iterable<ZenithTrack> tracks) {
    final result = <ZenithTrack>[];
    final seen = <String>{};
    for (final track in tracks) {
      final path = track.filePath.trim();
      if (path.isEmpty || !seen.add(path)) continue;
      result.add(track);
      if (result.length >= maxQueueTracks) break;
    }
    return result;
  }

  String _mediaSource(String path) {
    final uri = Uri.tryParse(path);
    if (uri != null && uri.scheme == 'file') return path;
    if (uri != null && path.contains('://')) return path;
    return Uri.file(path).toString();
  }

  Media _mediaForTrack(ZenithTrack track) =>
      Media(_mediaSource(track.filePath));

  void _resetShuffleState() {
    _shuffleBag.clear();
    _shuffleHistory.clear();
  }

  void _refillShuffleBag() {
    _shuffleBag
      ..clear()
      ..addAll(List<int>.generate(_queue.length, (i) => i));
    if (_index >= 0) _shuffleBag.remove(_index);
    _shuffleBag.shuffle(_random);
  }

  int _nextShuffleIndex() {
    if (_queue.length <= 1) return 0;
    if (_shuffleBag.isEmpty) _refillShuffleBag();
    final next = _shuffleBag.removeAt(0);
    if (_index >= 0 && _index != next) _shuffleHistory.add(_index);
    return next;
  }

  void _publishProgress({bool immediate = false}) {
    if (_disposed) return;
    if (!immediate) {
      final last = _lastProgressPublishAt;
      final now = DateTime.now();
      if (last != null &&
          now.difference(last) < const Duration(milliseconds: 40)) {
        _progressPublishTimer ??= Timer(const Duration(milliseconds: 40), () {
          _progressPublishTimer = null;
          _publishProgress(immediate: true);
        });
        return;
      }
    } else {
      _progressPublishTimer?.cancel();
      _progressPublishTimer = null;
    }
    _lastProgressPublishAt = DateTime.now();
    final value = PlaybackProgress(
      position: _position,
      duration: _duration,
      isPlaying: _isPlaying,
      isBuffering: _isBuffering,
    );
    if (_progressNotifier.value != value) _progressNotifier.value = value;
  }

  void _setError(String message, {Object? error, StackTrace? stack}) {
    _lastError = message;
    if (error != null) {
      debugPrint(
        'PlayerService: $message\n$error${stack == null ? '' : '\n$stack'}',
      );
    }
    notifyListeners();
  }

  void _switchToIndex(int nextIndex, {bool recordPlay = true}) {
    if (nextIndex < 0 || nextIndex >= _queue.length) return;
    final next = _queue[nextIndex];
    final changed = _index != nextIndex || _current?.filePath != next.filePath;
    if (changed) {
      _commitListenTime();
      _index = nextIndex;
      _current = next;
      _position = Duration.zero;
      _duration = Duration.zero;
      _audioBitrate = 0;
      _isCompleted = false;
      _tracks = const Tracks();
      _activeTrack = const Track();
      _trackingTrack = next;
      _trackingStartedAt = _isPlaying ? DateTime.now() : null;
      _accumulatedListen = Duration.zero;
      _hasRecordedCurrent = false;
      _publishProgress(immediate: true);
    }
    if (recordPlay && !_hasRecordedCurrent) {
      _statsService?.recordPlay(next);
      _hasRecordedCurrent = true;
    }
  }

  Future<void> setQueueAndPlay(
    List<ZenithTrack> tracks, {
    int startIndex = 0,
    bool autoPlaySimilar = false,
    bool followsLibrary = false,
  }) {
    return _runSerialized(
      () => _setQueueAndPlay(
        tracks,
        startIndex: startIndex,
        autoPlaySimilar: autoPlaySimilar,
        followsLibrary: followsLibrary,
      ),
    );
  }

  Future<void> _setQueueAndPlay(
    List<ZenithTrack> tracks, {
    required int startIndex,
    required bool autoPlaySimilar,
    required bool followsLibrary,
  }) async {
    if (tracks.isEmpty) return;
    final nextQueue = _normalizeQueue(tracks);
    if (nextQueue.isEmpty) {
      _setError('No playable tracks were found.');
      return;
    }
    final selectedPath = startIndex >= 0 && startIndex < tracks.length
        ? tracks[startIndex].filePath
        : null;
    final selectedIndex = selectedPath == null
        ? startIndex
        : nextQueue.indexWhere((track) => track.filePath == selectedPath);
    final nextIndex = _safeIndex(
      selectedIndex < 0 ? startIndex : selectedIndex,
      nextQueue.length,
    );
    _isPlaying = false;
    _isBuffering = false;
    _suppressAutoAdvance = false;
    _seekRequestId++;
    _pendingSeekPosition = null;
    _commitListenTime();
    _autoSimilarQueue = autoPlaySimilar
        ? List<ZenithTrack>.from(nextQueue)
        : <ZenithTrack>[];
    _queue
      ..clear()
      ..addAll(nextQueue);
    _queueFollowsLibrary = followsLibrary;
    _index = -1;
    _current = null;
    _resetShuffleState();
    _switchToIndex(nextIndex, recordPlay: false);
    final medias = nextQueue.map(_mediaForTrack).toList(growable: false);
    _lastError = null;
    _isCompleted = false;
    _publishProgress(immediate: true);
    notifyListeners();
    try {
      await _player.open(Playlist(medias, index: nextIndex), play: true);
      _switchToIndex(nextIndex);
      _lastError = null;
    } catch (error, stack) {
      _isPlaying = false;
      _isBuffering = false;
      _setError('Failed to open media: $error', error: error, stack: stack);
    }
    _publishProgress(immediate: true);
    notifyListeners();
  }

  Future<void> playTrackAt(int index) {
    return _runSerialized(() => _playTrackAt(index));
  }

  Future<void> _playTrackAt(int index) async {
    if (_queue.isEmpty || index < 0 || index >= _queue.length) return;
    _seekRequestId++;
    _pendingSeekPosition = null;
    _switchToIndex(index, recordPlay: false);
    _lastError = null;
    try {
      await _player.jump(index);
      await _player.play();
      _switchToIndex(index);
      _isPlaying = true;
      _isCompleted = false;
    } catch (error) {
      _setError('Failed to play track: $error', error: error);
    }
    _publishProgress(immediate: true);
    notifyListeners();
  }

  Future<void> reconcileLibrary(Iterable<ZenithTrack> libraryTracks) {
    return _runSerialized(() async {
      if (!_queueFollowsLibrary) return;
      final available = <String, ZenithTrack>{
        for (final track in libraryTracks) track.filePath: track,
      };
      final currentPath = _current?.filePath;
      final removedIndexes = <int>[];
      for (var i = 0; i < _queue.length; i++) {
        if (!available.containsKey(_queue[i].filePath)) {
          removedIndexes.add(i);
        }
      }
      final queuedPaths = _queue.map((track) => track.filePath).toSet();
      final additions = available.values
          .where((track) => !queuedPaths.contains(track.filePath))
          .take(maxQueueTracks - _queue.length)
          .toList(growable: false);
      if (removedIndexes.isEmpty && additions.isEmpty) {
        if (currentPath != null) _current = available[currentPath] ?? _current;
        return;
      }

      if (currentPath != null && !available.containsKey(currentPath)) {
        await _stopInternal();
        final replacement = _normalizeQueue(available.values);
        _queue
          ..clear()
          ..addAll(replacement);
        _index = -1;
        _current = null;
        _queueFollowsLibrary = true;
        if (replacement.isNotEmpty) {
          try {
            await _player.open(
              Playlist(replacement.map(_mediaForTrack).toList()),
              play: false,
            );
          } catch (error) {
            debugPrint('PlayerService: rebuilt native queue failed: $error');
          }
        }
        notifyListeners();
        return;
      }

      var nativeQueueNeedsRebuild = false;
      for (final queueIndex in removedIndexes.reversed) {
        try {
          await (_player as dynamic).remove(queueIndex);
        } catch (error) {
          debugPrint('PlayerService: native queue removal failed: $error');
          nativeQueueNeedsRebuild = true;
        }
        _queue.removeAt(queueIndex);
        if (queueIndex < _index) _index--;
      }
      for (final track in additions) {
        try {
          await _player.add(_mediaForTrack(track));
          _queue.add(track);
        } catch (error) {
          debugPrint('PlayerService: native queue append failed: $error');
          nativeQueueNeedsRebuild = true;
          _queue.add(track);
        }
      }
      if (nativeQueueNeedsRebuild && _queue.isNotEmpty) {
        try {
          await _player.open(
            Playlist(
              _queue.map(_mediaForTrack).toList(),
              index: _safeIndex(_index, _queue.length),
            ),
            play: _isPlaying,
          );
        } catch (error) {
          debugPrint('PlayerService: native queue rebuild failed: $error');
        }
      }
      if (_index >= 0 && _index < _queue.length) {
        _current = available[_queue[_index].filePath] ?? _queue[_index];
      }
      notifyListeners();
    });
  }

  /// Open and play a remote stream / network URL (http, https, rtmp,
  /// HLS, etc.) - a core VLC-like capability.
  Future<void> playUri(String url, {String? title}) {
    return _runSerialized(() => _playUri(url, title: title));
  }

  Future<void> _playUri(String url, {String? title}) async {
    final trimmed = url.trim();
    if (trimmed.isEmpty) return;
    final uri = Uri.tryParse(trimmed);
    const allowedSchemes = {'http', 'https', 'rtmp', 'rtmps', 'rtsp', 'udp'};
    if (uri == null || !allowedSchemes.contains(uri.scheme.toLowerCase())) {
      _setError('Unsupported stream URL scheme');
      return;
    }
    final path = uri.path;
    final filename = path
        .split('/')
        .lastWhere((s) => s.isNotEmpty, orElse: () => trimmed);
    final dot = filename.lastIndexOf('.');
    final extension = dot >= 0 ? filename.substring(dot + 1) : '';
    final track = ZenithTrack(
      filePath: trimmed,
      title: title ?? (dot > 0 ? filename.substring(0, dot) : filename),
      kind: ZenithTrack.detectKindFromExtension(extension),
    );
    _isPlaying = false;
    _isBuffering = false;
    _suppressAutoAdvance = false;
    _seekRequestId++;
    _pendingSeekPosition = null;
    _commitListenTime();
    _queue
      ..clear()
      ..add(track);
    _queueFollowsLibrary = false;
    _autoSimilarQueue = <ZenithTrack>[];
    _resetShuffleState();
    _index = -1;
    _current = null;
    _switchToIndex(0, recordPlay: false);
    _lastError = null;
    _isCompleted = false;
    _publishProgress(immediate: true);
    notifyListeners();
    try {
      await _player.open(Playlist([Media(trimmed)]), play: true);
      _switchToIndex(0);
      _lastError = null;
    } catch (error, stack) {
      _isPlaying = false;
      _isBuffering = false;
      _setError('Failed to open stream: $error', error: error, stack: stack);
    }
    _publishProgress(immediate: true);
    notifyListeners();
  }

  Future<void> play() {
    return _runSerialized(_playInternal);
  }

  Future<void> _playInternal() async {
    if (_queue.isEmpty) return;
    final wasPlaying = _isPlaying;
    try {
      if (!wasPlaying && _isCompleted && _duration > Duration.zero) {
        await _player.seek(Duration.zero);
        _position = Duration.zero;
      }
      await _player.play();
      _isPlaying = true;
      _isCompleted = false;
      _lastError = null;
    } catch (error) {
      _isPlaying = false;
      _setError('Play failed: $error', error: error);
    }
    _publishProgress(immediate: true);
    notifyListeners();
  }

  Future<void> pause() {
    return _runSerialized(_pauseInternal);
  }

  Future<void> _pauseInternal() async {
    try {
      await _player.pause();
      _isPlaying = false;
    } catch (error) {
      _setError('Pause failed: $error', error: error);
    }
    _commitListenTime();
    _publishProgress(immediate: true);
    notifyListeners();
  }

  Future<void> togglePlay() {
    return _runSerialized(() async {
      if (_queue.isEmpty) return;
      final previous = _isPlaying;
      final shouldPlay = !previous;
      _isPlaying = shouldPlay;
      _publishProgress(immediate: true);
      try {
        if (shouldPlay && _isCompleted && _duration > Duration.zero) {
          await _player.seek(Duration.zero);
          _position = Duration.zero;
        }
        await _player.playOrPause();
        _isCompleted = false;
        _lastError = null;
      } catch (error) {
        _isPlaying = previous;
        _setError('Play/pause failed: $error', error: error);
      }
      _publishProgress(immediate: true);
      notifyListeners();
    });
  }

  Future<void> seek(Duration position) {
    if (_duration <= Duration.zero) return Future<void>.value();
    final clamped = (position < Duration.zero
        ? Duration.zero
        : (position > _duration ? _duration : position));
    final requestId = ++_seekRequestId;
    _pendingSeekPosition = clamped;
    _position = clamped;
    _publishProgress(immediate: true);
    return _runSerialized(() async {
      if (requestId != _seekRequestId) return;
      try {
        await _player.seek(clamped);
        if (requestId == _seekRequestId) {
          _position = clamped;
          _pendingSeekPosition = null;
        }
      } catch (error) {
        if (requestId == _seekRequestId) _pendingSeekPosition = null;
        debugPrint('PlayerService.seek: $error');
      }
      _publishProgress(immediate: true);
    });
  }

  Future<void> _seekInternal(Duration position) async {
    if (_duration <= Duration.zero) return;
    _seekRequestId++;
    _pendingSeekPosition = null;
    final clamped = (position < Duration.zero
        ? Duration.zero
        : (position > _duration ? _duration : position));
    _position = clamped;
    _publishProgress(immediate: true);
    try {
      await _player.seek(clamped);
    } catch (error) {
      debugPrint('PlayerService.seek: $error');
    }
    _publishProgress(immediate: true);
  }

  Future<void> skipNext({bool recordSkip = true}) {
    return _runSerialized(() => _skipNextInternal(recordSkip: recordSkip));
  }

  Future<void> _skipNextInternal({required bool recordSkip}) async {
    if (_queue.isEmpty) return;
    if (recordSkip && _current != null) {
      _statsService?.recordSkip(_current!);
    }
    if (_loopMode == LoopModeOption.one) {
      await _seekInternal(Duration.zero);
      await _playInternal();
      return;
    }
    int next;
    if (_shuffleEnabled) {
      next = _nextShuffleIndex();
    } else {
      final candidate = _index + 1;
      if (candidate >= _queue.length) {
        if (_loopMode == LoopModeOption.all) {
          next = 0;
        } else {
          // No more tracks in the queue - try auto-play similar.
          if (_autoSimilarQueue.isNotEmpty) {
            final similar = _pickSimilar();
            if (similar != null) {
              final similarIndex = _queue.length;
              _queue.add(similar);
              try {
                await _player.add(_mediaForTrack(similar));
                await _playTrackAt(similarIndex);
              } catch (error) {
                _queue.removeLast();
                _setError(
                  'Failed to append similar track: $error',
                  error: error,
                );
              }
              return;
            }
          }
          await _pauseInternal();
          return;
        }
      } else {
        next = candidate;
      }
    }
    await _playTrackAt(next);
  }

  ZenithTrack? _pickSimilar() {
    if (_autoSimilarQueue.isEmpty) return null;
    final c = _current;
    if (c == null) return null;
    final queuedPaths = _queue.map((t) => t.filePath).toSet();
    final available = _autoSimilarQueue
        .where(
          (t) => t.filePath != c.filePath && !queuedPaths.contains(t.filePath),
        )
        .toList();
    if (available.isEmpty) return null;
    final sameArtist = available.where((t) => t.artist == c.artist).toList();
    final candidates = sameArtist.isNotEmpty ? sameArtist : available;
    return candidates[_random.nextInt(candidates.length)];
  }

  Future<void> skipPrevious() {
    return _runSerialized(_skipPreviousInternal);
  }

  Future<void> _skipPreviousInternal() async {
    if (_queue.isEmpty) return;
    if (_position > const Duration(seconds: 3)) {
      await _seekInternal(Duration.zero);
      return;
    }
    int prev;
    if (_shuffleEnabled) {
      if (_shuffleHistory.isNotEmpty) {
        prev = _shuffleHistory.removeLast();
      } else {
        prev = _nextShuffleIndex();
      }
    } else {
      final candidate = _index - 1;
      if (candidate < 0) {
        prev = _loopMode == LoopModeOption.all ? _queue.length - 1 : 0;
      } else {
        prev = candidate;
      }
    }
    await _playTrackAt(prev);
  }

  Future<void> setVolume(double value) {
    return _runSerialized(() async {
      final clamped = value.clamp(0.0, 1.0).toDouble();
      final previous = _volume;
      _volume = clamped;
      notifyListeners();
      try {
        await _player.setVolume(clamped * 100.0);
      } catch (error) {
        _volume = previous;
        _setError('Volume change failed: $error', error: error);
      }
      notifyListeners();
    });
  }

  Future<void> setSpeed(double value) {
    return _runSerialized(() async {
      final clamped = value.clamp(0.25, 3.0).toDouble();
      final previous = _speed;
      _speed = clamped;
      notifyListeners();
      try {
        await _player.setRate(clamped);
      } catch (error) {
        _speed = previous;
        _setError('Playback speed change failed: $error', error: error);
      }
      notifyListeners();
    });
  }

  Future<void> setShuffleEnabled(bool value) {
    return _runSerialized(() async {
      final previous = _shuffleEnabled;
      _shuffleEnabled = value;
      _resetShuffleState();
      notifyListeners();
      try {
        await _player.setShuffle(value);
      } catch (error) {
        _shuffleEnabled = previous;
        _resetShuffleState();
        _setError('Shuffle change failed: $error', error: error);
      }
      notifyListeners();
    });
  }

  Future<void> cycleLoopMode() async {
    final nextMode = switch (_loopMode) {
      LoopModeOption.off => LoopModeOption.all,
      LoopModeOption.all => LoopModeOption.one,
      LoopModeOption.one => LoopModeOption.off,
    };
    await setLoopMode(nextMode);
  }

  Future<void> setLoopMode(LoopModeOption mode) {
    return _runSerialized(() async {
      final previous = _loopMode;
      _loopMode = mode;
      notifyListeners();
      try {
        await _player.setPlaylistMode(_toMediaKitMode(mode));
      } catch (error) {
        _loopMode = previous;
        _setError('Loop mode change failed: $error', error: error);
      }
      notifyListeners();
    });
  }

  PlaylistMode _toMediaKitMode(LoopModeOption mode) {
    switch (mode) {
      case LoopModeOption.off:
        return PlaylistMode.none;
      case LoopModeOption.all:
        return PlaylistMode.loop;
      case LoopModeOption.one:
        return PlaylistMode.single;
    }
  }

  /// Select a subtitle track (incl. 'auto' / 'off'). VLC-like behaviour.
  Future<void> setSubtitleTrack(SubtitleTrack track) {
    return _runSerialized(() async {
      try {
        await _player.setSubtitleTrack(track);
      } catch (error) {
        debugPrint('PlayerService.setSubtitleTrack: $error');
      }
      notifyListeners();
    });
  }

  Future<void> setAudioTrack(AudioTrack track) {
    return _runSerialized(() async {
      try {
        await _player.setAudioTrack(track);
      } catch (error) {
        debugPrint('PlayerService.setAudioTrack: $error');
      }
      notifyListeners();
    });
  }

  Future<void> setVideoTrack(VideoTrack track) {
    return _runSerialized(() async {
      try {
        await _player.setVideoTrack(track);
      } catch (error) {
        debugPrint('PlayerService.setVideoTrack: $error');
      }
      notifyListeners();
    });
  }

  /// ReplayGain (mpv property). [mode] is 'off' | 'track' | 'album'.
  Future<void> setReplayGain(String mode, {double preampDb = 0.0}) async {
    await _applyMpvProperty('replaygain', mode);
    await _applyMpvProperty('replaygain-preamp', preampDb.toStringAsFixed(1));
    notifyListeners();
  }

  Future<void> stop() {
    return _runSerialized(_stopInternal);
  }

  Future<void> _stopInternal() async {
    _suppressAutoAdvance = true;
    _isPlaying = false;
    _isBuffering = false;
    _seekRequestId++;
    _pendingSeekPosition = null;
    try {
      await _player.stop();
      _isCompleted = true;
      _position = Duration.zero;
      _commitListenTime();
      unawaited(NotificationService.dismiss());
      _sleepTimer.cancel();
      _publishProgress(immediate: true);
      notifyListeners();
    } catch (error) {
      _setError('Stop failed: $error', error: error);
    }
  }

  /// Build the libmpv audio filter string from EQ + effects settings and
  /// apply it via setProperty.
  Future<void> applyAudioEffects(AppSettings settings) {
    return _runSerialized(() => _applyAudioEffects(settings));
  }

  Future<void> _applyAudioEffects(AppSettings settings) async {
    final parts = <String>[];
    if (settings.equalizerEnabled) {
      for (int i = 0; i < settings.equalizerGains.length && i < 10; i++) {
        final gain = settings.equalizerGains[i];
        if (gain.abs() > 0.05) {
          // equalizer=f=31:width_type=o:width=1:gain=5
          parts.add(
            'equalizer=f=${EqualizerPresets.centerFreqs[i]}:width_type=o:width=1:gain=$gain',
          );
        }
      }
    }
    if (settings.bassBoost > 0.05) {
      parts.add('bass=g=${settings.bassBoost.toStringAsFixed(1)}');
    }
    if (settings.virtualizer > 0.05) {
      parts.add(
        'earwax=delay=${(0.0001 + settings.virtualizer * 0.0001).toStringAsFixed(5)}',
      );
    }
    if (settings.reverbEnabled && settings.reverbAmount > 0.05) {
      final r = settings.reverbAmount.clamp(0.0, 1.0);
      parts.add(
        'aecho=1.0:0.7:${(50 + r * 100).toStringAsFixed(0)}:0.5:'
        '${(200 + r * 200).toStringAsFixed(0)}:0.3:1.0',
      );
    }
    if (settings.echoEnabled && settings.echoAmount > 0.05) {
      final e = settings.echoAmount.clamp(0.0, 1.0);
      parts.add(
        'aecho=0.8:0.9:${(1000 * (0.3 + e * 0.4)).toStringAsFixed(0)}:0.3:'
        '${(200 + e * 300).toStringAsFixed(0)}:0.25',
      );
    }
    if (settings.normalization) {
      parts.add('loudnorm=I=-16:TP=-1.5:LRA=11');
    }
    if (settings.loudnessEnhancer > 0.05) {
      parts.add(
        'volume=${(1.0 + settings.loudnessEnhancer * 0.5).toStringAsFixed(2)}',
      );
    }
    // ReplayGain is a standalone mpv property, applied independently of the
    // audio-filter chain so it stays correct even when the EQ filter is unchanged.
    await _applyReplayGain(settings);
    final filter = parts.join(',');
    if (filter == _afFilter) return;
    _afFilter = filter;
    await _applyMpvProperty('af', filter);
    notifyListeners();
  }

  Future<void> _applyReplayGain(AppSettings settings) async {
    await setReplayGain(
      settings.replayGainMode.name,
      preampDb: settings.replayGainPreamp,
    );
  }

  /// Apply an mpv option to the underlying native player.
  ///
  /// Uses [Player.platform.setProperty], the documented media_kit API for
  /// runtime libmpv property changes (e.g. the audio filter chain f).
  /// Falls back gracefully if the current media_kit build does not expose it.
  Future<void> _applyMpvProperty(String name, String value) async {
    try {
      final platform = _player.platform;
      if (platform == null) return;
      await (platform as dynamic).setProperty(name, value);
    } catch (error) {
      debugPrint('PlayerService._applyMpvProperty($name) unsupported: $error');
    }
  }

  /// Set sleep timer in minutes; pass 0 to cancel.
  void setSleepTimer(int minutes, {required void Function() onExpire}) {
    _sleepTimer.cancel();
    if (minutes <= 0) return;
    _sleepTimer.start(
      Duration(minutes: minutes),
      onExpire: () {
        pause();
        onExpire();
      },
    );
  }

  void clearSleepTimer() => _sleepTimer.cancel();

  /// Save a bookmark (resume position) for a track.
  void setBookmark(ZenithTrack track, Duration position) {
    var clamped = position;
    if (clamped < Duration.zero) clamped = Duration.zero;
    if (_duration > Duration.zero && clamped > _duration) clamped = _duration;
    _bookmarks[track.filePath] = clamped;
    unawaited(_persistBookmarks());
    notifyListeners();
  }

  void clearBookmark(ZenithTrack track) {
    _bookmarks.remove(track.filePath);
    unawaited(_persistBookmarks());
    notifyListeners();
  }

  /// Resume from the saved bookmark if any.
  Future<void> resumeBookmark(ZenithTrack track) async {
    final pos = _bookmarks[track.filePath];
    if (pos != null && pos > Duration.zero) {
      await seek(pos);
    }
  }

  Future<void> applySettings(AppSettings settings) async {
    _autoPlayNext = settings.autoPlayNext;
    NotificationService.configure(
      showMetadata: settings.showNotificationMetadata,
    );
    await setVolume(settings.volume);
    await setSpeed(settings.speed);
    await setShuffleEnabled(settings.shuffleEnabled);
    await setLoopMode(settings.loopMode);
    await applyAudioEffects(settings);
    await _applyMpvProperty(
      'gapless-audio',
      settings.gaplessPlayback ? 'yes' : 'no',
    );
    notifyListeners();
  }

  void _accumulateListenPosition(Duration position) {
    final previous = _lastListenPosition;
    if (_isPlaying &&
        !_isBuffering &&
        _trackingStartedAt != null &&
        previous != null) {
      final delta = position - previous;
      // Ignore seeks and stale native callbacks. Normal position updates are
      // much smaller; this keeps listening statistics tied to real playback.
      if (delta > Duration.zero && delta <= const Duration(seconds: 10)) {
        _accumulatedListen += delta;
      }
    }
    _lastListenPosition = position;
  }

  void _commitListenTime() {
    final track = _trackingTrack;
    if (track != null &&
        _trackingStartedAt != null &&
        _accumulatedListen > Duration.zero) {
      _statsService?.recordListen(track, _accumulatedListen);
    }
    _trackingStartedAt = _isPlaying ? DateTime.now() : null;
    _accumulatedListen = Duration.zero;
    _lastListenPosition = _position;
  }

  void _wireStreams() {
    _streamSubscriptions.add(
      _player.stream.position.listen((p) {
        var next = p;
        if (next < Duration.zero) next = Duration.zero;
        if (_duration > Duration.zero && next > _duration) next = _duration;
        final pending = _pendingSeekPosition;
        if (pending != null &&
            (next - pending).abs() > const Duration(milliseconds: 500)) {
          return;
        }
        _accumulateListenPosition(next);
        _position = next;
        _isCompleted = false;
        _publishProgress();
      }),
    );
    _streamSubscriptions.add(
      _player.stream.duration.listen((d) {
        _duration = d < Duration.zero ? Duration.zero : d;
        if (_duration > Duration.zero && _position > _duration) {
          _position = _duration;
        }
        if (_current != null && _duration > Duration.zero) {
          _current!.duration = _duration;
        }
        _publishProgress(immediate: true);
      }),
    );
    _streamSubscriptions.add(
      _player.stream.playing.listen((playing) {
        _isPlaying = playing;
        _isCompleted = false;
        if (playing) {
          // Start tracking listen time.
          if (_trackingStartedAt == null) {
            _trackingStartedAt = DateTime.now();
            _accumulatedListen = Duration.zero;
          }
          _lastListenPosition = _position;
          if (_current != null) {
            unawaited(NotificationService.show(_current!, true));
          }
        } else {
          _commitListenTime();
          unawaited(NotificationService.updatePlayState(false));
        }
        _publishProgress(immediate: true);
        notifyListeners();
      }),
    );
    _streamSubscriptions.add(
      _player.stream.buffering.listen((buffering) {
        if (_isBuffering == buffering) return;
        _isBuffering = buffering;
        if (buffering) _lastListenPosition = _position;
        _publishProgress(immediate: true);
      }),
    );
    _streamSubscriptions.add(
      _player.stream.completed.listen((completed) {
        _isCompleted = completed;
        if (completed) {
          _isPlaying = false;
          final suppress = _suppressAutoAdvance;
          _suppressAutoAdvance = false;
          if (!suppress && _autoPlayNext && _queue.length > 1) {
            unawaited(skipNext(recordSkip: false));
          }
        }
        _commitListenTime();
        _publishProgress(immediate: true);
        notifyListeners();
      }),
    );
    _streamSubscriptions.add(
      _player.stream.playlist.listen((playlist) {
        final index = playlist.index;
        if (index >= 0 && index < _queue.length) {
          _switchToIndex(index);
          _publishProgress(immediate: true);
          notifyListeners();
        }
      }),
    );
    _streamSubscriptions.add(
      _player.stream.audioBitrate.listen((bitrate) {
        if (bitrate == null) return;
        final value = bitrate.round();
        if (value > 0 && value != _audioBitrate) {
          _audioBitrate = value;
          notifyListeners();
        }
      }),
    );
    _streamSubscriptions.add(
      _player.stream.playlistMode.listen((_) {
        notifyListeners();
      }),
    );
    _streamSubscriptions.add(
      _player.stream.tracks.listen((tracks) {
        _tracks = tracks;
        notifyListeners();
      }),
    );
    _streamSubscriptions.add(
      _player.stream.track.listen((track) {
        _activeTrack = track;
        notifyListeners();
      }),
    );
    _streamSubscriptions.add(
      _player.stream.log.listen((log) {
        if (log.level == 'error') {
          _setError('Playback engine: ${log.text}');
        } else if (log.level == 'warn') {
          debugPrint('[media_kit ${log.level}] ${log.text}');
        }
      }),
    );
  }

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _progressPublishTimer?.cancel();
    for (final subscription in _streamSubscriptions) {
      unawaited(subscription.cancel());
    }
    _streamSubscriptions.clear();
    NotificationService.onPlayPause = null;
    NotificationService.onPrev = null;
    NotificationService.onNext = null;
    NotificationService.onStop = null;
    _progressNotifier.dispose();
    // Already-running native work completes before engine destruction; queued
    // work checks _disposed above and cannot resurrect playback after teardown.
    unawaited(_commandTail.then((_) => _player.dispose()));
    _sleepTimer.dispose();
    super.dispose();
  }
}
