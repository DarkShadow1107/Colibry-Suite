import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class YtdlpChannel {
  static const MethodChannel _method = MethodChannel(
    'com.colibry.converter/ytdlp',
  );

  final StreamController<YtdlpDownloadProgress> _downloadProgressController =
      StreamController<YtdlpDownloadProgress>.broadcast();
  final StreamController<double> _ffmpegProgressController =
      StreamController<double>.broadcast();
  final StreamController<FfmpegProgress> _ffmpegProgressEventController =
      StreamController<FfmpegProgress>.broadcast();
  final StreamController<YtdlpConvertProgress> _convertProgressController =
      StreamController<YtdlpConvertProgress>.broadcast();
  bool _disposed = false;
  int _operationSequence = 0;

  Stream<YtdlpDownloadProgress> get downloadProgress =>
      _downloadProgressController.stream;
  Stream<double> get ffmpegProgress => _ffmpegProgressController.stream;
  Stream<FfmpegProgress> get ffmpegProgressEvents =>
      _ffmpegProgressEventController.stream;
  Stream<YtdlpConvertProgress> get convertProgress =>
      _convertProgressController.stream;

  String _newOperationId(String prefix) =>
      '${prefix}_${DateTime.now().microsecondsSinceEpoch}_${++_operationSequence}';

  YtdlpChannel() {
    _method.setMethodCallHandler(_handleMethodCall);
  }

  Future<YtdlpReadyState> isReady() async {
    final result = await _method
        .invokeMapMethod<String, dynamic>('isReady')
        .timeout(const Duration(seconds: 5));
    if (result == null) {
      return const YtdlpReadyState(
        ready: false,
        error: 'no response from platform',
      );
    }
    return YtdlpReadyState(
      ready: (result['ready'] as bool?) ?? false,
      error: result['error'] as String?,
    );
  }

  Future<bool> waitUntilReady({
    Duration timeout = const Duration(seconds: 60),
    Duration pollInterval = const Duration(milliseconds: 250),
  }) async {
    final deadline = DateTime.now().add(timeout);
    while (DateTime.now().isBefore(deadline)) {
      try {
        final state = await isReady();
        if (state.ready) return true;
        if (state.error != null) return false;
      } on Object catch (e) {
        debugPrint('[YtdlpChannel] isReady retry after error: $e');
      }
      await Future<void>.delayed(pollInterval);
    }
    return false;
  }

  Future<void> _waitForReadyOrThrow() async {
    if (await waitUntilReady()) return;
    try {
      final state = await isReady();
      throw StateError(
        state.error ?? 'The media engine did not become ready in time',
      );
    } on StateError {
      rethrow;
    } on Object catch (e) {
      throw StateError('Unable to check media engine readiness: $e');
    }
  }

  Future<dynamic> _handleMethodCall(MethodCall call) async {
    if (_disposed) return null;
    switch (call.method) {
      case 'onDownloadProgress':
        final args = (call.arguments as Map?) ?? const {};
        final progress = (args['progress'] as num?)?.toDouble() ?? 0.0;
        final eta = (args['eta'] as num?)?.toInt() ?? 0;
        final operationId = args['operationId']?.toString();
        _downloadProgressController.add(
          YtdlpDownloadProgress(
            operationId: operationId,
            progress: progress.clamp(0.0, 100.0).toDouble(),
            eta: eta < 0 ? 0 : eta,
          ),
        );
        return null;
      case 'onFFmpegProgress':
        final args = (call.arguments as Map?) ?? const {};
        final progress = (args['progress'] as num?)?.toDouble() ?? 0.0;
        _ffmpegProgressController.add(progress);
        _ffmpegProgressEventController.add(
          FfmpegProgress(
            operationId: args['operationId']?.toString(),
            progress: progress.clamp(0.0, 1.0).toDouble(),
          ),
        );
        return null;
      case 'onConvertProgress':
        final args = (call.arguments as Map?) ?? const {};
        final progress = (args['progress'] as num?)?.toDouble() ?? 0.0;
        _convertProgressController.add(
          YtdlpConvertProgress(
            operationId: args['operationId']?.toString(),
            progress: progress.clamp(0.0, 1.0).toDouble(),
          ),
        );
        return null;
      default:
        return null;
    }
  }

  Future<String> getInfo({required String url, String? operationId}) async {
    await _waitForReadyOrThrow();
    debugPrint('[YtdlpChannel] invokeMethod(getInfo)');
    try {
      final result = await _method
          .invokeMethod<String>('getInfo', <String, dynamic>{
            'url': url,
            'operationId': operationId,
          })
          .timeout(const Duration(minutes: 2));
      debugPrint(
        '[YtdlpChannel] getInfo result length: ${result?.length ?? 0}',
      );
      return result ?? '';
    } on PlatformException catch (e) {
      debugPrint(
        '[YtdlpChannel] getInfo PlatformException: '
        'code=${e.code} message=${e.message} details=${e.details}',
      );
      rethrow;
    }
  }

  Future<List<Map<String, dynamic>>> getPlaylist({
    required String url,
    String? operationId,
  }) async {
    await _waitForReadyOrThrow();
    debugPrint('[YtdlpChannel] invokeMethod(getPlaylist)');
    final result = await _method
        .invokeMethod<String>('getPlaylist', <String, dynamic>{
          'url': url,
          'operationId': operationId,
        })
        .timeout(const Duration(minutes: 5));
    debugPrint(
      '[YtdlpChannel] getPlaylist result length: ${result?.length ?? 0}',
    );
    if (result == null || result.isEmpty) return <Map<String, dynamic>>[];
    dynamic decoded;
    try {
      decoded = jsonDecode(result);
    } on FormatException {
      final objects = <Map<String, dynamic>>[];
      for (final line in result.split('\n')) {
        final trimmed = line.trim();
        if (!trimmed.startsWith('{') || !trimmed.endsWith('}')) continue;
        try {
          final value = jsonDecode(trimmed);
          if (value is Map) {
            objects.add(Map<String, dynamic>.from(value));
          }
        } on FormatException {
          // Ignore logging/noise lines and let the empty-result check below
          // provide the user-facing error.
        }
      }
      return objects;
    }
    if (decoded is! List) return <Map<String, dynamic>>[];
    return decoded
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  Future<String> download({
    required String url,
    required String outputPath,
    String format = 'bestaudio/best',
    String? filenameHint,
    String? operationId,
    List<String> extraOptions = const <String>[],
  }) async {
    await _waitForReadyOrThrow();
    debugPrint(
      '[YtdlpChannel] invokeMethod(download) out="$outputPath" '
      'hint=$filenameHint operation=$operationId fmt=$format',
    );
    try {
      final result = await _method
          .invokeMethod<String>('download', <String, dynamic>{
            'url': url,
            'outputPath': outputPath,
            'format': format,
            'filenameHint': filenameHint,
            'operationId': operationId,
            'extraOptions': extraOptions,
          })
          .timeout(const Duration(minutes: 15));
      debugPrint('[YtdlpChannel] download returned: "${result ?? '<null>'}"');
      return result ?? '';
    } on PlatformException catch (e) {
      debugPrint(
        '[YtdlpChannel] download PlatformException code=${e.code} msg=${e.message} details=${e.details}',
      );
      rethrow;
    }
  }

  Future<void> cancelOperation(String operationId) async {
    if (operationId.isEmpty) return;
    try {
      await _method.invokeMethod<bool>('cancelOperation', <String, dynamic>{
        'operationId': operationId,
      });
    } on MissingPluginException {
      // Older native builds do not expose cancellation; generation guards
      // still prevent a late result from changing the current UI state.
    } catch (error) {
      debugPrint('[YtdlpChannel] cancel failed for $operationId: $error');
    }
  }

  Future<Map<String, dynamic>> executeCommand({
    required List<String> args,
  }) async {
    final result = await _method.invokeMapMethod<String, dynamic>(
      'executeCommand',
      <String, dynamic>{'args': args},
    );
    return result ?? <String, dynamic>{};
  }

  Future<FfmpegRunResult> runFFmpeg({
    required List<String> args,
    String? operationId,
  }) async {
    final effectiveOperationId = operationId ?? _newOperationId('ffmpeg');
    debugPrint(
      '[YtdlpChannel] invokeMethod(runFFmpeg) ${args.length} args '
      'preview=${args.take(6).join(' ')}…',
    );
    try {
      final result = await _method
          .invokeMapMethod<String, dynamic>('runFFmpeg', <String, dynamic>{
            'args': args,
            'operationId': effectiveOperationId,
          })
          .timeout(
            const Duration(minutes: 15),
            onTimeout: () {
              unawaited(cancelOperation(effectiveOperationId));
              throw TimeoutException('FFmpeg run timed out');
            },
          );
      final rc = (result?['rc'] as num?)?.toInt() ?? -1;
      final stdout = (result?['stdout'] as String?) ?? '';
      final stderr = (result?['stderr'] as String?) ?? '';
      debugPrint(
        '[YtdlpChannel] runFFmpeg rc=$rc stdoutLen=${stdout.length} '
        'stderrLen=${stderr.length}',
      );
      return FfmpegRunResult(rc: rc, stdout: stdout, stderr: stderr);
    } on PlatformException catch (e) {
      debugPrint(
        '[YtdlpChannel] runFFmpeg PlatformException code=${e.code} msg=${e.message} details=${e.details}',
      );
      rethrow;
    }
  }

  Future<FfmpegRunResult> runFFmpegWithProgress({
    required List<String> args,
    double totalDuration = 0,
    String? operationId,
  }) async {
    final effectiveOperationId = operationId ?? _newOperationId('ffmpeg');
    debugPrint(
      '[YtdlpChannel] invokeMethod(runFFmpegWithProgress) ${args.length} args '
      'totalDuration=${totalDuration}s',
    );
    try {
      final result = await _method
          .invokeMapMethod<String, dynamic>(
            'runFFmpegWithProgress',
            <String, dynamic>{
              'args': args,
              'totalDuration': totalDuration,
              'operationId': effectiveOperationId,
            },
          )
          .timeout(
            const Duration(minutes: 15),
            onTimeout: () {
              unawaited(cancelOperation(effectiveOperationId));
              throw TimeoutException('FFmpeg run timed out');
            },
          );
      final rc = (result?['rc'] as num?)?.toInt() ?? -1;
      final stdout = (result?['stdout'] as String?) ?? '';
      final stderr = (result?['stderr'] as String?) ?? '';
      final durationMs = (result?['durationMs'] as num?)?.toInt() ?? 0;
      debugPrint(
        '[YtdlpChannel] runFFmpegWithProgress rc=$rc stdoutLen=${stdout.length} '
        'stderrLen=${stderr.length} durationMs=$durationMs',
      );
      return FfmpegRunResult(
        rc: rc,
        stdout: stdout,
        stderr: stderr,
        durationMs: durationMs,
      );
    } on PlatformException catch (e) {
      debugPrint(
        '[YtdlpChannel] runFFmpegWithProgress PlatformException code=${e.code} msg=${e.message}',
      );
      rethrow;
    }
  }

  /// Transcodes the audio at [inputPath] to AAC at the given [bitrate] using
  /// Android's built-in MediaCodec. Works on every Android 5.0+ device
  /// without requiring FFmpeg. The output is written to [outputPath] as a
  /// `.m4a` file (AAC-in-MP4).
  Future<MediaCodecConvertResult> convertWithMediaCodec({
    required String inputPath,
    required String outputPath,
    required int bitrate,
    String? operationId,
  }) async {
    final effectiveOperationId =
        operationId ?? _newOperationId('mediacodec_aac');
    debugPrint(
      '[YtdlpChannel] invokeMethod(convertWithMediaCodec) in="$inputPath" '
      'out="$outputPath" bitrate=$bitrate',
    );
    try {
      final result = await _method
          .invokeMapMethod<String, dynamic>(
            'convertWithMediaCodec',
            <String, dynamic>{
              'inputPath': inputPath,
              'outputPath': outputPath,
              'bitrate': bitrate,
              'operationId': effectiveOperationId,
            },
          )
          .timeout(
            const Duration(minutes: 15),
            onTimeout: () {
              unawaited(cancelOperation(effectiveOperationId));
              throw TimeoutException('MediaCodec conversion timed out');
            },
          );
      final rc = (result?['rc'] as num?)?.toInt() ?? -1;
      final outPath = (result?['outputPath'] as String?) ?? outputPath;
      final outSize = (result?['outputSize'] as num?)?.toInt() ?? 0;
      final stderr = (result?['stderr'] as String?) ?? '';
      debugPrint(
        '[YtdlpChannel] convertWithMediaCodec rc=$rc outSize=${outSize}B',
      );
      return MediaCodecConvertResult(
        rc: rc,
        outputPath: outPath,
        outputSize: outSize,
        stderr: stderr,
      );
    } on PlatformException catch (e) {
      debugPrint(
        '[YtdlpChannel] convertWithMediaCodec PlatformException code=${e.code} msg=${e.message}',
      );
      rethrow;
    }
  }

  Future<FfmpegInfo> getFfmpegInfo() async {
    try {
      final result = await _method.invokeMapMethod<String, dynamic>(
        'getFfmpegInfo',
      );
      if (result == null) {
        return const FfmpegInfo(found: false);
      }
      return FfmpegInfo(
        found: (result['found'] as bool?) ?? false,
        path: result['path'] as String?,
        size: (result['size'] as num?)?.toInt() ?? 0,
        executable: (result['executable'] as bool?) ?? false,
        error: result['error'] as String?,
        details: result['details'] as String?,
        findStrategy: result['findStrategy'] as String?,
        attempts: _parseAttempts(result['attempts']),
      );
    } on PlatformException catch (e) {
      debugPrint(
        '[YtdlpChannel] getFfmpegInfo PlatformException: ${e.message}',
      );
      return FfmpegInfo(found: false, path: null, error: e.message);
    }
  }

  Future<FfmpegCapabilities> getFfmpegCapabilities() async {
    try {
      final result = await _method.invokeMapMethod<String, dynamic>(
        'getFfmpegCapabilities',
      );
      if (result == null) return const FfmpegCapabilities.unknown();
      return FfmpegCapabilities.fromMap(result);
    } on MissingPluginException {
      return const FfmpegCapabilities.unknown(
        error: 'Native codec probing is unavailable',
      );
    } on PlatformException catch (e) {
      debugPrint(
        '[YtdlpChannel] getFfmpegCapabilities PlatformException: ${e.message}',
      );
      return FfmpegCapabilities.unknown(error: e.message ?? e.code);
    }
  }

  Future<FfmpegTestResult> testFfmpeg() async {
    try {
      final result = await _method.invokeMapMethod<String, dynamic>(
        'testFfmpeg',
      );
      if (result == null) {
        return FfmpegTestResult(
          ok: false,
          message: 'no response from platform',
        );
      }
      return FfmpegTestResult(
        ok: (result['rc'] as num?)?.toInt() == 0,
        rc: (result['rc'] as num?)?.toInt() ?? -1,
        stdout: (result['stdout'] as String?) ?? '',
        stderr: (result['stderr'] as String?) ?? '',
        launchMethod: result['launchMethod'] as String?,
        findStrategy: result['findStrategy'] as String?,
        attempts: _parseAttempts(result['attempts']),
      );
    } on PlatformException catch (e) {
      debugPrint(
        '[YtdlpChannel] testFfmpeg PlatformException code=${e.code} msg=${e.message} details=${e.details}',
      );
      return FfmpegTestResult(
        ok: false,
        rc: -1,
        message: e.message ?? e.code,
        details: e.details?.toString(),
      );
    }
  }

  static List<FfmpegAttempt> _parseAttempts(dynamic v) {
    if (v is! List) return const [];
    return v
        .whereType<Map>()
        .map((e) => FfmpegAttempt.fromMap(e))
        .toList(growable: false);
  }

  Future<FfmpegDebugInfo> debugFFmpeg() async {
    try {
      final result = await _method.invokeMapMethod<String, dynamic>(
        'debugFFmpeg',
      );
      if (result == null) {
        return const FfmpegDebugInfo.ok(
          summary: 'no response from platform',
          fields: <String, String>{},
          extractionDirContents: <FfmpegDirEntry>[],
          candidates: <FfmpegCandidate>[],
          nativeLibContents: <FfmpegDirEntry>[],
        );
      }
      return FfmpegDebugInfo.fromMap(result);
    } on PlatformException catch (e) {
      debugPrint(
        '[YtdlpChannel] debugFFmpeg PlatformException code=${e.code} msg=${e.message} details=${e.details}',
      );
      return FfmpegDebugInfo.error(
        code: e.code,
        message: e.message ?? '',
        details: e.details?.toString() ?? '',
      );
    }
  }

  Future<FfmpegForceExtractResult> forceExtractFFmpeg() async {
    try {
      final result = await _method.invokeMapMethod<String, dynamic>(
        'forceExtractFFmpeg',
      );
      if (result == null) {
        return const FfmpegForceExtractResult(
          success: false,
          log: 'no response from platform',
          ffmpegPath: null,
        );
      }
      return FfmpegForceExtractResult(
        success: (result['ffmpegFound'] as bool?) ?? false,
        log: (result['log'] as String?) ?? '',
        ffmpegPath: result['ffmpegPath'] as String?,
        ffmpegDirExists: (result['ffmpegDirExists'] as bool?) ?? false,
        ffmpegSize: (result['ffmpegSize'] as num?)?.toInt() ?? 0,
        ffmpegExecutable: (result['ffmpegExecutable'] as bool?) ?? false,
        initThrew: (result['initThrew'] as bool?) ?? false,
        initError: result['initError'] as String?,
        arch: result['arch'] as String?,
      );
    } on PlatformException catch (e) {
      debugPrint(
        '[YtdlpChannel] forceExtractFFmpeg PlatformException code=${e.code} msg=${e.message} details=${e.details}',
      );
      return FfmpegForceExtractResult(
        success: false,
        log: 'PlatformException ${e.code}: ${e.message}\n${e.details ?? ''}',
        ffmpegPath: null,
      );
    }
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _method.setMethodCallHandler(null);
    _downloadProgressController.close();
    _ffmpegProgressController.close();
    _ffmpegProgressEventController.close();
    _convertProgressController.close();
  }
}

class YtdlpDownloadProgress {
  final String? operationId;
  final double progress;
  final int eta;
  const YtdlpDownloadProgress({
    this.operationId,
    required this.progress,
    required this.eta,
  });
}

class YtdlpConvertProgress {
  final String? operationId;
  final double progress;
  const YtdlpConvertProgress({this.operationId, required this.progress});
}

class YtdlpReadyState {
  final bool ready;
  final String? error;
  const YtdlpReadyState({required this.ready, this.error});
}

class FfmpegRunResult {
  final int rc;
  final String stdout;
  final String stderr;
  final int durationMs;
  const FfmpegRunResult({
    required this.rc,
    this.stdout = '',
    required this.stderr,
    this.durationMs = 0,
  });
}

class FfmpegProgress {
  final String? operationId;
  final double progress;
  const FfmpegProgress({this.operationId, required this.progress});
}

class MediaCodecConvertResult {
  final int rc;
  final String outputPath;
  final int outputSize;
  final String stderr;
  const MediaCodecConvertResult({
    required this.rc,
    required this.outputPath,
    this.outputSize = 0,
    this.stderr = '',
  });
}

class FfmpegInfo {
  final bool found;
  final String? path;
  final int size;
  final bool executable;
  final String? error;
  final String? details;
  final String? findStrategy;
  final List<FfmpegAttempt> attempts;
  const FfmpegInfo({
    required this.found,
    this.path,
    this.size = 0,
    this.executable = false,
    this.error,
    this.details,
    this.findStrategy,
    this.attempts = const [],
  });

  String get humanSize {
    if (size <= 0) return '0 B';
    if (size < 1024) return '$size B';
    if (size < 1024 * 1024) {
      return '${(size / 1024).toStringAsFixed(1)} KB';
    }
    return '${(size / 1024 / 1024).toStringAsFixed(1)} MB';
  }
}

class FfmpegCapabilities {
  final bool known;
  final bool ffmpegFound;
  final bool probeOk;
  final bool mediaCodecAac;
  final String? path;
  final List<String> encoders;
  final List<String> muxers;
  final String? error;

  const FfmpegCapabilities({
    required this.known,
    required this.ffmpegFound,
    required this.probeOk,
    required this.mediaCodecAac,
    this.path,
    this.encoders = const [],
    this.muxers = const [],
    this.error,
  });

  const FfmpegCapabilities.unknown({this.error})
    : known = false,
      ffmpegFound = false,
      probeOk = false,
      mediaCodecAac = false,
      path = null,
      encoders = const [],
      muxers = const [];

  factory FfmpegCapabilities.fromMap(Map<String, dynamic> map) {
    return FfmpegCapabilities(
      known: (map['known'] as bool?) ?? true,
      ffmpegFound: (map['ffmpegFound'] as bool?) ?? false,
      probeOk: (map['probeOk'] as bool?) ?? false,
      mediaCodecAac: (map['mediaCodecAac'] as bool?) ?? false,
      path: map['path'] as String?,
      encoders:
          (map['encoders'] as List?)?.whereType<String>().toList(
            growable: false,
          ) ??
          const [],
      muxers:
          (map['muxers'] as List?)?.whereType<String>().toList(
            growable: false,
          ) ??
          const [],
      error: map['error'] as String?,
    );
  }
}

class FfmpegTestResult {
  final bool ok;
  final int rc;
  final String stdout;
  final String stderr;
  final String? message;
  final String? details;
  final String? launchMethod;
  final String? findStrategy;
  final List<FfmpegAttempt> attempts;
  const FfmpegTestResult({
    required this.ok,
    this.rc = -1,
    this.stdout = '',
    this.stderr = '',
    this.message,
    this.details,
    this.launchMethod,
    this.findStrategy,
    this.attempts = const [],
  });
}

class FfmpegAttempt {
  final String strategy;
  final String path;
  final bool exists;
  final bool canExecute;
  final bool copied;
  final bool verifyOk;
  final String? error;
  const FfmpegAttempt({
    required this.strategy,
    required this.path,
    required this.exists,
    required this.canExecute,
    required this.copied,
    required this.verifyOk,
    this.error,
  });

  factory FfmpegAttempt.fromMap(Map<dynamic, dynamic> m) {
    return FfmpegAttempt(
      strategy: (m['strategy'] as String?) ?? '<unknown>',
      path: (m['path'] as String?) ?? '',
      exists: (m['exists'] as bool?) ?? false,
      canExecute: (m['canExecute'] as bool?) ?? false,
      copied: (m['copied'] as bool?) ?? false,
      verifyOk: (m['verifyOk'] as bool?) ?? false,
      error: m['error'] as String?,
    );
  }

  String render() {
    final ok = verifyOk ? '✓' : '✗';
    final parts = <String>[
      '$ok $strategy',
      'path=$path',
      'exists=$exists',
      'exec=$canExecute',
      'copied=$copied',
    ];
    final s = parts.join(' ');
    return error == null ? s : '$s\n    $error';
  }
}

class FfmpegDirEntry {
  final String path;
  final String name;
  final bool isFile;
  final bool isDir;
  final int size;
  final bool canRead;
  final bool canExecute;
  const FfmpegDirEntry({
    required this.path,
    required this.name,
    required this.isFile,
    required this.isDir,
    required this.size,
    required this.canRead,
    required this.canExecute,
  });

  factory FfmpegDirEntry.fromMap(Map<dynamic, dynamic> m) {
    return FfmpegDirEntry(
      path: (m['path'] as String?) ?? '',
      name: (m['name'] as String?) ?? '',
      isFile: (m['isFile'] as bool?) ?? false,
      isDir: (m['isDir'] as bool?) ?? false,
      size: (m['size'] as num?)?.toInt() ?? 0,
      canRead: (m['canRead'] as bool?) ?? false,
      canExecute: (m['canExecute'] as bool?) ?? false,
    );
  }
}

class FfmpegCandidate {
  final String path;
  final bool exists;
  final bool isFile;
  final bool canExecute;
  final int size;
  const FfmpegCandidate({
    required this.path,
    required this.exists,
    required this.isFile,
    required this.canExecute,
    required this.size,
  });

  factory FfmpegCandidate.fromMap(Map<dynamic, dynamic> m) {
    return FfmpegCandidate(
      path: (m['path'] as String?) ?? '',
      exists: (m['exists'] as bool?) ?? false,
      isFile: (m['isFile'] as bool?) ?? false,
      canExecute: (m['canExecute'] as bool?) ?? false,
      size: (m['size'] as num?)?.toInt() ?? 0,
    );
  }
}

class FfmpegDebugInfo {
  final String? errorCode;
  final String? errorMessage;
  final String? errorDetails;

  final String? arch;
  final String? allAbis;
  final String? nativeLibraryDir;
  final String? noBackupFilesDir;
  final String? codeCacheDir;
  final String? cacheDir;
  final String? externalFilesDir;
  final String? extractionDir;
  final bool? extractionDirExists;
  final List<FfmpegDirEntry> extractionDirContents;
  final List<FfmpegCandidate> candidates;
  final List<FfmpegDirEntry> nativeLibContents;
  final bool? libffmpegZipSoExists;
  final int? libffmpegZipSoSize;
  final bool? libffmpegSoExists;
  final int? libffmpegSoSize;
  final bool? libqjsSoExists;
  final int? libqjsSoSize;
  final bool? libpythonSoExists;
  final int? libpythonSoSize;
  final bool? libpythonZipSoExists;
  final int? libpythonZipSoSize;
  final String? ffmpegInPath;
  final int? ffmpegSize;
  final bool? ffmpegExecutable;
  final String? findStrategy;
  final List<FfmpegAttempt> attempts;
  final bool? isFFmpegInitialized;
  final String? initError;
  final String? packageName;
  final int? sdkInt;
  final String? model;
  final String? manufacturer;
  final bool? bundledFfmpegAvailable;
  final String? bundledFfmpegAssetPath;
  final String? bundledFfmpegLibAssetDir;
  final List<String> bundledAssetContents;

  const FfmpegDebugInfo({
    this.errorCode,
    this.errorMessage,
    this.errorDetails,
    this.arch,
    this.allAbis,
    this.nativeLibraryDir,
    this.noBackupFilesDir,
    this.codeCacheDir,
    this.cacheDir,
    this.externalFilesDir,
    this.extractionDir,
    this.extractionDirExists,
    this.extractionDirContents = const [],
    this.candidates = const [],
    this.nativeLibContents = const [],
    this.libffmpegZipSoExists,
    this.libffmpegZipSoSize,
    this.libffmpegSoExists,
    this.libffmpegSoSize,
    this.libqjsSoExists,
    this.libqjsSoSize,
    this.libpythonSoExists,
    this.libpythonSoSize,
    this.libpythonZipSoExists,
    this.libpythonZipSoSize,
    this.ffmpegInPath,
    this.ffmpegSize,
    this.ffmpegExecutable,
    this.findStrategy,
    this.attempts = const [],
    this.isFFmpegInitialized,
    this.initError,
    this.packageName,
    this.sdkInt,
    this.model,
    this.manufacturer,
    this.bundledFfmpegAvailable,
    this.bundledFfmpegAssetPath,
    this.bundledFfmpegLibAssetDir,
    this.bundledAssetContents = const [],
  });

  const FfmpegDebugInfo.ok({
    required String summary,
    required Map<String, String> fields,
    required List<FfmpegDirEntry> extractionDirContents,
    required List<FfmpegCandidate> candidates,
    required List<FfmpegDirEntry> nativeLibContents,
  }) : this(
         errorMessage: summary,
         extractionDirContents: extractionDirContents,
         candidates: candidates,
         nativeLibContents: nativeLibContents,
       );

  const FfmpegDebugInfo.error({
    required String code,
    required String message,
    required String details,
  }) : this(errorCode: code, errorMessage: message, errorDetails: details);

  factory FfmpegDebugInfo.fromMap(Map<dynamic, dynamic> m) {
    List<FfmpegDirEntry> parseList(dynamic v) {
      if (v is! List) return const [];
      return v
          .whereType<Map>()
          .map((e) => FfmpegDirEntry.fromMap(e))
          .toList(growable: false);
    }

    List<FfmpegCandidate> parseCandidates(dynamic v) {
      if (v is! List) return const [];
      return v
          .whereType<Map>()
          .map((e) => FfmpegCandidate.fromMap(e))
          .toList(growable: false);
    }

    List<FfmpegAttempt> parseAttempts(dynamic v) {
      if (v is! List) return const [];
      return v
          .whereType<Map>()
          .map((e) => FfmpegAttempt.fromMap(e))
          .toList(growable: false);
    }

    return FfmpegDebugInfo(
      arch: m['arch'] as String?,
      allAbis: m['allAbis'] as String?,
      nativeLibraryDir: m['nativeLibraryDir'] as String?,
      noBackupFilesDir: m['noBackupFilesDir'] as String?,
      codeCacheDir: m['codeCacheDir'] as String?,
      cacheDir: m['cacheDir'] as String?,
      externalFilesDir: m['externalFilesDir'] as String?,
      extractionDir: m['extractionDir'] as String?,
      extractionDirExists: m['extractionDirExists'] as bool?,
      extractionDirContents: parseList(m['extractionDirContents']),
      candidates: parseCandidates(m['candidates']),
      nativeLibContents: parseList(m['nativeLibContents']),
      libffmpegZipSoExists: m['libffmpegZipSoExists'] as bool?,
      libffmpegZipSoSize: (m['libffmpegZipSoSize'] as num?)?.toInt(),
      libffmpegSoExists: m['libffmpegSoExists'] as bool?,
      libffmpegSoSize: (m['libffmpegSoSize'] as num?)?.toInt(),
      libqjsSoExists: m['libqjsSoExists'] as bool?,
      libqjsSoSize: (m['libqjsSoSize'] as num?)?.toInt(),
      libpythonSoExists: m['libpythonSoExists'] as bool?,
      libpythonSoSize: (m['libpythonSoSize'] as num?)?.toInt(),
      libpythonZipSoExists: m['libpythonZipSoExists'] as bool?,
      libpythonZipSoSize: (m['libpythonZipSoSize'] as num?)?.toInt(),
      ffmpegInPath: m['ffmpegInPath'] as String?,
      ffmpegSize: (m['ffmpegSize'] as num?)?.toInt(),
      ffmpegExecutable: m['ffmpegExecutable'] as bool?,
      findStrategy: m['findStrategy'] as String?,
      attempts: parseAttempts(m['attempts']),
      isFFmpegInitialized: m['isFFmpegInitialized'] as bool?,
      initError: m['initError'] as String?,
      packageName: m['packageName'] as String?,
      sdkInt: (m['sdkInt'] as num?)?.toInt(),
      model: m['model'] as String?,
      manufacturer: m['manufacturer'] as String?,
      bundledFfmpegAvailable: m['bundledFfmpegAvailable'] as bool?,
      bundledFfmpegAssetPath: m['bundledFfmpegAssetPath'] as String?,
      bundledFfmpegLibAssetDir: m['bundledFfmpegLibAssetDir'] as String?,
      bundledAssetContents:
          (m['bundledAssetContents'] as List?)?.whereType<String>().toList(
            growable: false,
          ) ??
          const <String>[],
    );
  }

  String get summary {
    if (errorCode != null) {
      return '$errorCode: $errorMessage';
    }
    if (ffmpegInPath == null) {
      return 'FFmpeg binary NOT FOUND on this device.';
    }
    return 'FFmpeg FOUND at: $ffmpegInPath (${_fmtSize(ffmpegSize ?? 0)})';
  }

  String renderReport() {
    final buf = StringBuffer();
    buf.writeln('=== FFmpeg Debug Report ===');
    buf.writeln();
    buf.writeln('Device');
    buf.writeln('  Model:           $manufacturer $model');
    buf.writeln('  SDK:             $sdkInt');
    buf.writeln('  Package:         $packageName');
    buf.writeln('  Arch (ABIs):     $allAbis  -> using: $arch');
    buf.writeln();
    buf.writeln('Native Library Dir');
    buf.writeln('  $nativeLibraryDir');
    buf.writeln(
      '  libffmpeg.zip.so:  exists=$libffmpegZipSoExists size=${_fmtSize(libffmpegZipSoSize ?? 0)}',
    );
    buf.writeln(
      '  libffmpeg.so:      exists=$libffmpegSoExists size=${_fmtSize(libffmpegSoSize ?? 0)}',
    );
    buf.writeln(
      '  libqjs.so:         exists=$libqjsSoExists size=${_fmtSize(libqjsSoSize ?? 0)}',
    );
    buf.writeln(
      '  libpython.so:      exists=$libpythonSoExists size=${_fmtSize(libpythonSoSize ?? 0)}',
    );
    buf.writeln(
      '  libpython.zip.so:  exists=$libpythonZipSoExists size=${_fmtSize(libpythonZipSoSize ?? 0)}',
    );
    if (nativeLibContents.isNotEmpty) {
      buf.writeln('  Contents:');
      for (final e in nativeLibContents) {
        buf.writeln('    - ${e.name}  (${_fmtSize(e.size)})');
      }
    }
    buf.writeln();
    buf.writeln('App data dirs');
    buf.writeln('  noBackupFilesDir: $noBackupFilesDir');
    buf.writeln('  codeCacheDir:     $codeCacheDir');
    buf.writeln('  cacheDir:         $cacheDir');
    buf.writeln('  externalFilesDir: $externalFilesDir');
    buf.writeln();
    buf.writeln('Extraction Dir');
    buf.writeln('  extractionDir:    $extractionDir');
    buf.writeln('  exists:           $extractionDirExists');
    if (extractionDirContents.isNotEmpty) {
      buf.writeln('  Contents:');
      for (final e in extractionDirContents) {
        final flag = e.isDir ? 'd' : (e.canExecute ? 'x' : '-');
        buf.writeln('    [$flag] ${e.path}  (${_fmtSize(e.size)})');
      }
    } else if (extractionDirExists == true) {
      buf.writeln('  (empty)');
    }
    buf.writeln();
    buf.writeln('FFmpeg state');
    buf.writeln('  isFFmpegInitialized: $isFFmpegInitialized');
    buf.writeln('  initError:           ${initError ?? "<none>"}');
    buf.writeln('  ffmpegInPath:        $ffmpegInPath');
    buf.writeln('  ffmpegSize:          ${_fmtSize(ffmpegSize ?? 0)}');
    buf.writeln('  ffmpegExecutable:    $ffmpegExecutable');
    buf.writeln('  findStrategy:        $findStrategy');
    if (attempts.isNotEmpty) {
      buf.writeln();
      buf.writeln('Find attempts:');
      for (var i = 0; i < attempts.length; i++) {
        final a = attempts[i];
        buf.writeln('  [${i + 1}] ${a.render()}');
      }
    }
    buf.writeln();
    buf.writeln('Bundled FFmpeg asset');
    buf.writeln('  available: $bundledFfmpegAvailable');
    buf.writeln('  ffmpeg path:  $bundledFfmpegAssetPath');
    buf.writeln('  lib path:     $bundledFfmpegLibAssetDir');
    if (bundledAssetContents.isNotEmpty) {
      buf.writeln('  contents:');
      for (final c in bundledAssetContents) {
        buf.writeln('    - $c');
      }
    }
    buf.writeln();
    buf.writeln('Search candidates (most relevant first):');
    final hits = candidates.where((c) => c.exists).toList();
    final misses = candidates.where((c) => !c.exists).toList();
    if (hits.isNotEmpty) {
      buf.writeln('  EXISTS:');
      for (final c in hits) {
        buf.writeln(
          '    - ${c.path}  file=${c.isFile} exec=${c.canExecute} size=${_fmtSize(c.size)}',
        );
      }
    }
    if (misses.isNotEmpty) {
      buf.writeln('  MISSING (first 8):');
      for (final c in misses.take(8)) {
        buf.writeln('    - ${c.path}');
      }
      if (misses.length > 8) {
        buf.writeln('    ... and ${misses.length - 8} more');
      }
    }
    if (errorCode != null) {
      buf.writeln();
      buf.writeln('ERROR: $errorCode');
      if (errorMessage != null) buf.writeln('  $errorMessage');
      if (errorDetails != null && errorDetails!.isNotEmpty) {
        buf.writeln('  $errorDetails');
      }
    }
    return buf.toString();
  }

  String _fmtSize(int b) {
    if (b <= 0) return '0 B';
    if (b < 1024) return '$b B';
    if (b < 1024 * 1024) return '${(b / 1024).toStringAsFixed(1)} KB';
    if (b < 1024 * 1024 * 1024) {
      return '${(b / 1024 / 1024).toStringAsFixed(1)} MB';
    }
    return '${(b / 1024 / 1024 / 1024).toStringAsFixed(2)} GB';
  }
}

class FfmpegForceExtractResult {
  final bool success;
  final String log;
  final String? ffmpegPath;
  final bool ffmpegDirExists;
  final int ffmpegSize;
  final bool ffmpegExecutable;
  final bool initThrew;
  final String? initError;
  final String? arch;
  const FfmpegForceExtractResult({
    required this.success,
    required this.log,
    this.ffmpegPath,
    this.ffmpegDirExists = false,
    this.ffmpegSize = 0,
    this.ffmpegExecutable = false,
    this.initThrew = false,
    this.initError,
    this.arch,
  });
}
