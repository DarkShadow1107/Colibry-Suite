import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';

import '../models/audio_format.dart';
import '../models/track_info.dart';
import '../models/conversion_job.dart';
import '../services/conversion_service.dart';
import '../services/notification_service.dart';
import '../services/settings_service.dart';
import '../services/youtube_service.dart';
import '../services/ytdlp_channel.dart';

export '../models/audio_format.dart' show AudioFormat, AudioFormatX;

class HistoryEntry {
  final String title;
  final String author;
  final String outputPath;
  final DateTime timestamp;
  final bool success;
  final String? errorMessage;
  const HistoryEntry({
    required this.title,
    required this.author,
    required this.outputPath,
    required this.timestamp,
    required this.success,
    this.errorMessage,
  });

  Map<String, dynamic> toJson() => {
    'title': title,
    'author': author,
    'outputPath': outputPath,
    'timestamp': timestamp.toIso8601String(),
    'success': success,
    'errorMessage': errorMessage,
  };

  static HistoryEntry? fromJson(Map<String, dynamic> json) {
    final timestamp = DateTime.tryParse(json['timestamp']?.toString() ?? '');
    final title = json['title']?.toString();
    final author = json['author']?.toString();
    if (timestamp == null || title == null || author == null) return null;
    return HistoryEntry(
      title: title,
      author: author,
      outputPath: json['outputPath']?.toString() ?? '',
      timestamp: timestamp,
      success: json['success'] is bool && json['success'] as bool,
      errorMessage: json['errorMessage']?.toString(),
    );
  }
}

class ConverterProvider extends ChangeNotifier with WidgetsBindingObserver {
  ConverterProvider({
    SettingsService? settingsService,
    YtdlpChannel? ytdlpChannel,
  }) : _settingsService = settingsService,
       _ytdlpChannel = ytdlpChannel ?? YtdlpChannel() {
    WidgetsBinding.instance.addObserver(this);
    _youtubeService = YouTubeService(_ytdlpChannel);
    _conversionService = ConversionService(_ytdlpChannel);
    final s = _settingsService;
    if (s != null) {
      selectedFormat = s.format;
      s.addListener(_onSettingsChanged);
      unawaited(_loadHistory());
    }
    _refreshFfmpegInfo();
  }

  final YtdlpChannel _ytdlpChannel;
  late final YouTubeService _youtubeService;
  late final ConversionService _conversionService;
  final SettingsService? _settingsService;

  PlaylistInfo? playlistInfo;
  TrackInfo? singleTrackInfo;
  List<ConversionJob> jobs = [];
  bool isConverting = false;
  String? errorMessage;
  bool isPlaylist = false;
  bool isLoading = false;
  int playlistLoadCount = 0;
  AudioFormat selectedFormat = AudioFormat.aac256;
  AudioFormatCapabilities formatCapabilities =
      const AudioFormatCapabilities.unknown();
  List<String> outputBatch = [];
  List<HistoryEntry> history = [];
  bool isPaused = false;
  int? _startTimeMs;
  FfmpegInfo ffmpegInfo = const FfmpegInfo(found: false);
  bool ffmpegInfoLoading = false;
  int _analysisGeneration = 0;
  int _conversionGeneration = 0;
  int _operationSequence = 0;
  bool _isDisposed = false;
  final Map<int, String> _activeOperationIds = {};
  String? _analysisOperationId;
  Future<void> _historySaveQueue = Future<void>.value();
  bool _historyDirty = false;

  static const int maxDownloadBytes = 512 * 1024 * 1024;

  @override
  void notifyListeners() {
    if (!_isDisposed) super.notifyListeners();
  }

  Future<void> _loadHistory() async {
    final settings = _settingsService;
    if (settings == null) return;
    final rawEntries = await settings.loadHistory();
    if (_isDisposed || _historyDirty) return;
    final entries = <HistoryEntry>[];
    for (final raw in rawEntries) {
      final entry = HistoryEntry.fromJson(raw);
      if (entry != null) entries.add(entry);
    }
    history = entries.take(100).toList(growable: true);
    notifyListeners();
  }

  void _persistHistory() {
    final settings = _settingsService;
    if (settings == null) return;
    _historyDirty = true;
    final snapshot = history
        .take(100)
        .map((entry) => entry.toJson())
        .toList(growable: false);
    _historySaveQueue = _historySaveQueue
        .catchError((_) {})
        .then((_) => settings.saveHistory(snapshot))
        .catchError((Object error) {
          debugPrint('Conversion history could not be saved: $error');
        });
    unawaited(_historySaveQueue);
  }

  void _onSettingsChanged() {
    if (_settingsService == null) return;
    if (selectedFormat != _settingsService.format) {
      selectedFormat = _settingsService.format;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    _analysisGeneration++;
    _conversionGeneration++;
    final analysisOperationId = _analysisOperationId;
    if (analysisOperationId != null) {
      unawaited(_ytdlpChannel.cancelOperation(analysisOperationId));
    }
    for (final operationId in _activeOperationIds.values) {
      unawaited(_ytdlpChannel.cancelOperation(operationId));
    }
    WidgetsBinding.instance.removeObserver(this);
    _settingsService?.removeListener(_onSettingsChanged);
    _ytdlpChannel.dispose();
    super.dispose();
  }

  void setFormat(AudioFormat f) {
    if (selectedFormat == f) return;
    selectedFormat = f;
    notifyListeners();
  }

  void pause() {
    isPaused = true;
    notifyListeners();
  }

  void resume() {
    isPaused = false;
    notifyListeners();
  }

  Future<void> retryFailed() async {
    if (isConverting) return;
    for (final job in jobs) {
      if (job.status == ConversionStatus.failed) {
        job.status = ConversionStatus.pending;
        job.errorMessage = null;
        job.errorTitle = null;
        job.errorDetails = null;
        job.errorSuggestion = null;
        job.failureStage = ConversionFailureStage.unknown;
        job.downloadedBytes = -1;
        job.progress = 0;
      }
    }
    notifyListeners();
    await startConversion();
  }

  Future<void> _refreshFfmpegInfo() async {
    ffmpegInfoLoading = true;
    notifyListeners();
    try {
      // Discovery extracts/copies the executable when needed; keep the two
      // native probes ordered so they cannot race over the same destination.
      final capabilities = await _ytdlpChannel.getFfmpegCapabilities();
      ffmpegInfo = await _ytdlpChannel.getFfmpegInfo();
      formatCapabilities = AudioFormatCapabilities(
        known: capabilities.known,
        mediaCodecAac: capabilities.mediaCodecAac,
        ffmpegAvailable: capabilities.ffmpegFound && capabilities.probeOk,
        encoders: capabilities.encoders
            .map((value) => value.toLowerCase())
            .toSet(),
        muxers: capabilities.muxers.map((value) => value.toLowerCase()).toSet(),
        error: capabilities.error,
      );
      debugPrint(
        '[ConverterProvider] ffmpegInfo found=${ffmpegInfo.found} '
        'path=${ffmpegInfo.path} size=${ffmpegInfo.size} '
        'exec=${ffmpegInfo.executable} err=${ffmpegInfo.error} '
        'supported=${formatCapabilities.supportedCount}',
      );
    } catch (e) {
      debugPrint('[ConverterProvider] ffmpegInfo failed: $e');
      ffmpegInfo = FfmpegInfo(found: false, error: e.toString());
      formatCapabilities = AudioFormatCapabilities(
        known: true,
        mediaCodecAac: false,
        ffmpegAvailable: false,
        error: e.toString(),
      );
    } finally {
      ffmpegInfoLoading = false;
      notifyListeners();
    }
  }

  Future<void> refreshFfmpegInfo() => _refreshFfmpegInfo();

  Future<FfmpegTestResult> testFfmpeg() async {
    debugPrint('[ConverterProvider] testFfmpeg invoked');
    return _ytdlpChannel.testFfmpeg();
  }

  Future<FfmpegDebugInfo> debugFFmpeg() async {
    debugPrint('[ConverterProvider] debugFFmpeg invoked');
    return _ytdlpChannel.debugFFmpeg();
  }

  Future<FfmpegForceExtractResult> forceExtractFFmpeg() async {
    debugPrint('[ConverterProvider] forceExtractFFmpeg invoked');
    final res = await _ytdlpChannel.forceExtractFFmpeg();
    // After re-extraction, refresh the cached info so the UI updates.
    await _refreshFfmpegInfo();
    return res;
  }

  Future<void> analyzeUrl(String url) async {
    if (isConverting) {
      errorMessage =
          'Finish the current conversion before analyzing another link.';
      notifyListeners();
      return;
    }

    final trimmedUrl = url.trim();
    final previousOperationId = _analysisOperationId;
    if (previousOperationId != null) {
      unawaited(_ytdlpChannel.cancelOperation(previousOperationId));
    }
    final generation = ++_analysisGeneration;
    final operationId = _analysisOperationId = 'analysis_$generation';
    debugPrint('[ConverterProvider] analyzeUrl start');
    isLoading = true;
    errorMessage = null;
    playlistLoadCount = 0;
    playlistInfo = null;
    singleTrackInfo = null;
    jobs = [];
    outputBatch = [];
    isPlaylist = false;
    notifyListeners();

    try {
      if (trimmedUrl.isEmpty) {
        throw const FormatException('Paste a YouTube video or playlist link');
      }

      if (_youtubeService.isPlaylist(trimmedUrl)) {
        debugPrint('[ConverterProvider] detected playlist');
        isPlaylist = true;
        final result = await _youtubeService.getPlaylistInfo(
          trimmedUrl,
          operationId: operationId,
          onProgress: (loaded, _) {
            if (generation != _analysisGeneration) return;
            playlistLoadCount = loaded;
            notifyListeners();
          },
        );
        if (generation != _analysisGeneration) return;
        playlistInfo = result;
        debugPrint(
          '[ConverterProvider] playlist parsed: '
          '${playlistInfo!.tracks.length} tracks, '
          'title="${playlistInfo!.title}"',
        );
        singleTrackInfo = null;
        jobs = playlistInfo!.tracks
            .asMap()
            .entries
            .map(
              (e) => ConversionJob(
                track: e.value,
                index: e.key,
                total: playlistInfo!.tracks.length,
              ),
            )
            .toList();
      } else {
        debugPrint('[ConverterProvider] detected single track');
        isPlaylist = false;
        debugPrint('[ConverterProvider] calling getTrackInfo...');
        final result = await _youtubeService.getTrackInfo(
          trimmedUrl,
          operationId: operationId,
        );
        if (generation != _analysisGeneration) return;
        singleTrackInfo = result;
        debugPrint(
          '[ConverterProvider] getTrackInfo ok: '
          'id=${singleTrackInfo!.videoId} '
          'title="${singleTrackInfo!.title}"',
        );
        playlistInfo = null;
        jobs = [ConversionJob(track: singleTrackInfo!, index: 0, total: 1)];
      }
    } catch (e, st) {
      if (generation != _analysisGeneration) return;
      debugPrint('[ConverterProvider] analyzeUrl FAILED: $e');
      debugPrint('[ConverterProvider] stack: $st');
      errorMessage = _friendlyError(e, 'Could not analyze this link');
      jobs = [];
      singleTrackInfo = null;
      playlistInfo = null;
      isPlaylist = false;
    } finally {
      if (generation == _analysisGeneration) {
        if (identical(_analysisOperationId, operationId)) {
          _analysisOperationId = null;
        }
        isLoading = false;
        debugPrint(
          '[ConverterProvider] analyzeUrl done. isLoading=$isLoading, '
          'jobs=${jobs.length}, hasError=${errorMessage != null}',
        );
        notifyListeners();
      }
    }
  }

  String _friendlyError(Object error, String fallback) {
    var message = error.toString().trim();
    message = message.replaceFirst(
      RegExp(r'^(Exception|FormatException|StateError):\s*'),
      '',
    );
    if (message.isEmpty) return fallback;
    return message.length > 600 ? '${message.substring(0, 597)}...' : message;
  }

  void onInputChanged() {
    final operationId = _analysisOperationId;
    var changed = false;
    if (operationId != null) {
      _analysisGeneration++;
      _analysisOperationId = null;
      isLoading = false;
      changed = true;
      unawaited(_ytdlpChannel.cancelOperation(operationId));
    }
    if (errorMessage != null) {
      debugPrint('[ConverterProvider] input changed, clearing error');
      errorMessage = null;
      changed = true;
    }
    if (changed) notifyListeners();
  }

  Future<void> analyzeMultipleUrls(List<String> urls) async {
    if (isConverting) return;
    final generation = ++_analysisGeneration;
    final operationId = _analysisOperationId = 'analysis_$generation';
    isLoading = true;
    errorMessage = null;
    jobs = [];
    playlistInfo = null;
    singleTrackInfo = null;
    outputBatch = [];
    notifyListeners();
    final tracks = <TrackInfo>[];
    final seenVideoIds = <String>{};
    int i = 0;
    for (final rawUrl in urls) {
      if (generation != _analysisGeneration) return;
      final url = rawUrl.trim();
      if (url.isEmpty) continue;
      i++;
      playlistLoadCount = i;
      try {
        final t = await _youtubeService.getTrackInfo(
          url,
          operationId: operationId,
        );
        if (seenVideoIds.add(t.videoId)) tracks.add(t);
      } catch (e) {
        debugPrint('[ConverterProvider] skipped URL "$url": $e');
      }
      if (generation != _analysisGeneration) return;
      notifyListeners();
    }
    if (tracks.isEmpty) {
      errorMessage = 'No valid YouTube video links were found.';
    }
    jobs = tracks
        .asMap()
        .entries
        .map(
          (e) =>
              ConversionJob(track: e.value, index: e.key, total: tracks.length),
        )
        .toList();
    isLoading = false;
    if (identical(_analysisOperationId, operationId)) {
      _analysisOperationId = null;
    }
    notifyListeners();
  }

  Future<void> cancel() async {
    final analysisOperationId = _analysisOperationId;
    if (analysisOperationId != null) {
      _analysisGeneration++;
      _analysisOperationId = null;
      unawaited(_ytdlpChannel.cancelOperation(analysisOperationId));
      isLoading = false;
    }

    if (isConverting) {
      _conversionGeneration++;
      isPaused = false;
      for (final operationId in _activeOperationIds.values) {
        unawaited(_ytdlpChannel.cancelOperation(operationId));
      }
    }

    if (analysisOperationId != null || isConverting) {
      errorMessage = 'Conversion cancelled.';
      notifyListeners();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if ((state == AppLifecycleState.inactive ||
            state == AppLifecycleState.paused ||
            state == AppLifecycleState.detached) &&
        (isLoading || isConverting)) {
      unawaited(cancel());
    }
  }

  Future<void> startConversion() async {
    if (jobs.isEmpty || isConverting) return;

    final pendingJobs = jobs
        .where((job) => job.status != ConversionStatus.completed)
        .toList(growable: false);
    if (pendingJobs.isEmpty) return;

    if (!formatCapabilities.known) {
      await _refreshFfmpegInfo();
    }
    final formatSupport = formatCapabilities.supportFor(selectedFormat);
    if (!formatSupport.isAvailable) {
      errorMessage = formatSupport.reason.isEmpty
          ? '${selectedFormat.label} is not available on this device.'
          : '${selectedFormat.label} is not available: ${formatSupport.reason}';
      notifyListeners();
      return;
    }

    final generation = ++_conversionGeneration;
    isConverting = true;
    errorMessage = null;
    _startTimeMs = DateTime.now().millisecondsSinceEpoch;
    notifyListeners();

    final concurrentLimit = _settingsService?.concurrentDownloads ?? 1;
    final outputFolder = _settingsService?.outputFolder ?? 'App Documents';
    final customOutputFolder = _settingsService?.customOutputFolder ?? '';
    final quality = _settingsService?.defaultQuality ?? 'High (256kbps)';
    final format = selectedFormat;

    try {
      final batchSize = concurrentLimit.clamp(1, pendingJobs.length).toInt();
      for (int start = 0; start < pendingJobs.length; start += batchSize) {
        if (generation != _conversionGeneration) break;
        final end = start + batchSize > pendingJobs.length
            ? pendingJobs.length
            : start + batchSize;
        final batch = pendingJobs.sublist(start, end);
        await Future.wait(
          batch.map(
            (job) => _processJob(
              job.index,
              outputFolder,
              customOutputFolder,
              quality,
              format,
              generation,
            ),
          ),
        );
        while (isPaused && generation == _conversionGeneration) {
          await Future<void>.delayed(const Duration(milliseconds: 200));
        }
      }
    } catch (e, st) {
      debugPrint('[ConverterProvider] conversion batch failed: $e');
      debugPrint('[ConverterProvider] stack: $st');
      errorMessage = _friendlyError(e, 'The conversion stopped unexpectedly');
    } finally {
      if (!_isDisposed) {
        if (_settingsService?.autoClearCompleted ?? false) {
          jobs.removeWhere((job) => job.status == ConversionStatus.completed);
        }
        isConverting = false;
        isPaused = false;
        notifyListeners();
      }
    }
  }

  Future<void> _processJob(
    int idx,
    String outputFolder,
    String customOutputFolder,
    String quality,
    AudioFormat format,
    int generation,
  ) async {
    final job = jobs[idx];
    if (job.status == ConversionStatus.completed) return;
    job.status = ConversionStatus.downloading;
    job.errorMessage = null;
    job.errorTitle = null;
    job.errorDetails = null;
    job.errorSuggestion = null;
    job.failureStage = ConversionFailureStage.unknown;
    job.downloadedBytes = -1;
    job.outputFormat = format;
    final operationNumber = ++_operationSequence;
    final operationId = 'job${idx}_$operationNumber';
    _activeOperationIds[idx] = operationId;
    debugPrint(
      '[ConverterProvider] _processJob[$idx] start: title="${job.track.title}" '
      'fmt=${format.label} outFolder=$outputFolder',
    );
    notifyListeners();

    String? downloadedAudio;
    Directory? tempDirCreated;
    bool reachedConversion = false;

    try {
      _throwIfConversionCancelled(generation);
      if (job.track.duration > const Duration(hours: 6)) {
        throw const _JobUserException(
          title: 'Audio too long',
          message: 'This source exceeds the 6-hour conversion limit.',
          suggestion: 'Choose a shorter source and try again.',
          stage: ConversionFailureStage.download,
        );
      }
      final tempDir = await getTemporaryDirectory();
      final tempDirPath =
          '${tempDir.path}${Platform.pathSeparator}zenith_dl_'
          '${_safePathSegment(job.track.videoId)}_$operationNumber';
      tempDirCreated = Directory(tempDirPath);
      if (!await tempDirCreated.exists()) {
        await tempDirCreated.create(recursive: true);
      }
      debugPrint('[ConverterProvider] _processJob[$idx] tempDir=$tempDirPath');

      _throwIfConversionCancelled(generation);
      debugPrint('[ConverterProvider] _processJob[$idx] step=downloadAudio');
      downloadedAudio = await _youtubeService.downloadAudio(
        url: job.track.url,
        outputDir: tempDirPath,
        filenameHint: 'source_$operationNumber',
        operationId: operationId,
        onProgress: (p) {
          job.progress = (p * 0.3).clamp(0.0, 0.3).toDouble();
          notifyListeners();
        },
      );
      _throwIfConversionCancelled(generation);
      final dlSize = File(downloadedAudio).existsSync()
          ? File(downloadedAudio).lengthSync()
          : -1;
      job.downloadedBytes = dlSize;
      debugPrint(
        '[ConverterProvider] _processJob[$idx] downloadAudio OK: '
        'path="$downloadedAudio" size=${dlSize}B',
      );

      if (dlSize <= 0) {
        throw _JobUserException(
          title: 'Download failed',
          message:
              'yt-dlp downloaded 0 bytes for "${job.track.title}". The video may be region-locked, age-restricted, private, or the URL is invalid. Try a different video or check your network connection.',
          details: 'Output dir: $tempDirPath\nFile: $downloadedAudio',
          suggestion:
              '• Try a different YouTube video\n'
              '• Check your internet connection\n'
              '• Make sure the video is public and not region-locked\n'
              '• Update yt-dlp: open settings and tap "Test FFmpeg"',
          stage: ConversionFailureStage.download,
        );
      }

      if (dlSize > maxDownloadBytes) {
        throw const _JobUserException(
          title: 'Download too large',
          message: 'This audio file exceeds the 512 MB download limit.',
          suggestion: 'Choose a shorter source and try again.',
          stage: ConversionFailureStage.download,
        );
      }

      job.status = ConversionStatus.converting;
      reachedConversion = true;
      _throwIfConversionCancelled(generation);
      notifyListeners();

      debugPrint(
        '[ConverterProvider] _processJob[$idx] step=convert fmt=${format.label}',
      );
      final outputPath = await _conversionService.convert(
        track: job.track,
        audioPath: downloadedAudio,
        format: format,
        outputFolder: outputFolder,
        customOutputFolder: customOutputFolder,
        quality: quality,
        capabilities: formatCapabilities,
        operationId: operationId,
        isCancelled: () => _isDisposed || generation != _conversionGeneration,
        onProgress: (progress) {
          job.progress = (0.3 + progress * 0.7).clamp(0.0, 1.0).toDouble();
          notifyListeners();
        },
      );
      _throwIfConversionCancelled(generation);
      debugPrint(
        '[ConverterProvider] _processJob[$idx] convert OK: $outputPath '
        'size=${File(outputPath).existsSync() ? File(outputPath).lengthSync() : -1}B',
      );

      await _cleanupFile(downloadedAudio);
      try {
        if (await tempDirCreated.exists()) {
          await tempDirCreated.delete(recursive: true);
        }
      } catch (e) {
        debugPrint('[ConverterProvider] tempDir cleanup failed: $e');
      }

      job.status = ConversionStatus.completed;
      job.progress = 1.0;
      job.outputPath = outputPath;
      outputBatch.add(outputPath);
      if (_settingsService?.notifications ?? true) {
        unawaited(
          ConversionNotificationService.showCompleted(
            title: job.track.title,
            outputPath: outputPath,
            notificationKey: outputPath,
          ),
        );
      }
      history.insert(
        0,
        HistoryEntry(
          title: job.track.title,
          author: job.track.author,
          outputPath: outputPath,
          timestamp: DateTime.now(),
          success: true,
        ),
      );
      if (history.length > 100) history.removeRange(100, history.length);
      _persistHistory();

      debugPrint('[ConverterProvider] _processJob[$idx] DONE — completed');
      notifyListeners();
    } catch (e, st) {
      if (e is _OperationCancelled ||
          generation != _conversionGeneration ||
          _isDisposed) {
        job.status = ConversionStatus.pending;
        job.progress = 0;
        await _cleanupFile(downloadedAudio);
        if (tempDirCreated != null) {
          try {
            if (await tempDirCreated.exists()) {
              await tempDirCreated.delete(recursive: true);
            }
          } catch (_) {}
        }
        notifyListeners();
        return;
      }
      debugPrint('[ConverterProvider] _processJob[$idx] FAILED: $e');
      debugPrint('[ConverterProvider] stack: $st');
      job.status = ConversionStatus.failed;

      String title;
      String message;
      String? details;
      String? suggestion;
      ConversionFailureStage stage;

      if (e is _JobUserException) {
        title = e.title;
        message = e.message;
        details = e.details;
        suggestion = e.suggestion;
        stage = e.stage;
      } else if (e is UnsupportedFormatException) {
        title = 'Format not available';
        stage = ConversionFailureStage.conversion;
        message = e.message;
        suggestion =
            '• Open Settings → Output Format to see the current codec probe\n'
            '• Use a format marked as supported on this device';
      } else if (e is MediaCodecException) {
        title = 'Conversion failed';
        stage = ConversionFailureStage.conversion;
        final tail = _tailOf(e.stderr, 30);
        final parts = <String>[];
        if (e.message.isNotEmpty) parts.add(e.message);
        if (tail.isNotEmpty) {
          parts.add('Diagnostics (last ${tail.split('\n').length} lines):');
          parts.add(tail);
        }
        message = parts.join('\n\n');
        details = e.message;
        suggestion =
            '• Try a different YouTube video\n'
            '• Restart the app\n'
            '• If the problem persists, the source audio may be in a format '
            'this device cannot decode';
      } else if (e is FfmpegException) {
        title = 'Conversion failed';
        stage = ConversionFailureStage.conversion;
        final tail = _tailOf(e.stderr, 30);
        final parts = <String>[e.message];
        if (tail.isNotEmpty) {
          parts.add('Diagnostics (last ${tail.split('\n').length} lines):');
          parts.add(tail);
        }
        message = parts.join('\n\n');
        details = e.message;
        suggestion =
            '• Try another supported format\n'
            '• Check the source audio and try again';
      } else {
        final exStr = e.toString();
        final isZeroByte =
            exStr.contains('0 bytes') ||
            exStr.toLowerCase().contains('empty file');
        if (isZeroByte) {
          title = 'Download failed';
          stage = ConversionFailureStage.download;
          message =
              'yt-dlp downloaded 0 bytes for "${job.track.title}". The video may be region-locked, age-restricted, or the URL is invalid.';
          suggestion =
              '• Try a different YouTube video\n'
              '• Check your internet connection\n'
              '• Make sure the video is public';
        } else if (reachedConversion) {
          title = 'Conversion failed';
          stage = ConversionFailureStage.conversion;
          message = exStr;
          suggestion =
              '• Try a different output format\n'
              '• Open Settings → About → Test FFmpeg\n'
              '• Restart the app';
        } else {
          title = 'Download failed';
          stage = ConversionFailureStage.download;
          message = exStr;
          suggestion =
              '• Check your internet connection\n'
              '• Try a different YouTube video\n'
              '• Try again in a few seconds';
        }
        details = exStr;
      }

      job.errorTitle = title;
      job.errorMessage = message;
      job.errorDetails = details;
      job.errorSuggestion = suggestion;
      job.failureStage = stage;

      history.insert(
        0,
        HistoryEntry(
          title: job.track.title,
          author: job.track.author,
          outputPath: '',
          timestamp: DateTime.now(),
          success: false,
          errorMessage: message,
        ),
      );
      if (history.length > 100) history.removeRange(100, history.length);
      _persistHistory();
      await _cleanupFile(downloadedAudio);
      if (tempDirCreated != null) {
        try {
          if (await tempDirCreated.exists()) {
            await tempDirCreated.delete(recursive: true);
          }
        } catch (e) {
          debugPrint('[ConverterProvider] tempDir cleanup failed: $e');
        }
      }
      notifyListeners();
    } finally {
      if (_activeOperationIds[idx] == operationId) {
        _activeOperationIds.remove(idx);
      }
    }
  }

  void _throwIfConversionCancelled(int generation) {
    if (_isDisposed || generation != _conversionGeneration) {
      throw const _OperationCancelled();
    }
  }

  String _safePathSegment(String value) {
    final safe = value.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    return safe.isEmpty ? 'track' : safe;
  }

  Future<void> _cleanupFile(String? path) async {
    if (path == null || path.isEmpty) return;
    try {
      final file = File(path);
      if (await file.exists()) await file.delete();
    } catch (e) {
      debugPrint('[ConverterProvider] file cleanup failed: $e');
    }
  }

  String _tailOf(String text, int maxLines) {
    if (text.isEmpty) return '';
    final lines = text.split('\n').where((l) => l.trim().isNotEmpty).toList();
    if (lines.isEmpty) return '';
    final start = lines.length > maxLines ? lines.length - maxLines : 0;
    return lines.sublist(start).join('\n');
  }

  int get completedCount =>
      jobs.where((j) => j.status == ConversionStatus.completed).length;

  int get failedCount =>
      jobs.where((j) => j.status == ConversionStatus.failed).length;

  double get overallProgress => jobs.isEmpty
      ? 0.0
      : jobs
                .map(
                  (j) =>
                      j.status == ConversionStatus.completed ? 1.0 : j.progress,
                )
                .reduce((a, b) => a + b) /
            jobs.length;

  String get eta {
    if (!isConverting || _startTimeMs == null) return '';
    final elapsed = DateTime.now().millisecondsSinceEpoch - _startTimeMs!;
    final completed = completedCount + failedCount;
    if (completed == 0) return '';
    final avgPer = elapsed / completed;
    final remaining = (jobs.length - completed) * avgPer;
    final secs = (remaining / 1000).round();
    if (secs < 60) return '${secs}s remaining';
    final m = secs ~/ 60;
    final s = secs % 60;
    return '${m}m ${s}s remaining';
  }

  void reset() {
    if (isConverting) return;
    _analysisGeneration++;
    final operationId = _analysisOperationId;
    _analysisOperationId = null;
    if (operationId != null) {
      unawaited(_ytdlpChannel.cancelOperation(operationId));
    }
    _conversionGeneration++;
    playlistInfo = null;
    singleTrackInfo = null;
    jobs = [];
    isConverting = false;
    errorMessage = null;
    isPlaylist = false;
    isLoading = false;
    playlistLoadCount = 0;
    outputBatch = [];
    isPaused = false;
    notifyListeners();
  }

  void clearHistory() {
    history.clear();
    _persistHistory();
    notifyListeners();
  }
}

class _OperationCancelled implements Exception {
  const _OperationCancelled();
}

class _JobUserException implements Exception {
  final String title;
  final String message;
  final String? details;
  final String? suggestion;
  final ConversionFailureStage stage;
  const _JobUserException({
    required this.title,
    required this.message,
    this.details,
    this.suggestion,
    required this.stage,
  });
  @override
  String toString() => message;
}
