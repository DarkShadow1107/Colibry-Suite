import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../models/audio_format.dart';
import '../models/track_info.dart';
import 'ytdlp_channel.dart';

class ConversionService {
  ConversionService(this._channel, {Dio? dio})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              connectTimeout: const Duration(seconds: 15),
              sendTimeout: const Duration(seconds: 15),
              receiveTimeout: const Duration(seconds: 30),
            ),
          );

  final YtdlpChannel _channel;
  final Dio _dio;
  Future<void> _conversionTail = Future<void>.value();
  int _operationSequence = 0;
  static const int maxOutputBytes = 512 * 1024 * 1024;

  Future<String> downloadThumbnail(String url) async {
    final uri = Uri.tryParse(url);
    if (url.trim().isEmpty || uri == null || !uri.hasScheme) {
      throw const FormatException('Thumbnail URL is empty or invalid');
    }

    final dir = await getTemporaryDirectory();
    final thumbDir = Directory(
      '${dir.path}${Platform.pathSeparator}zenith_thumbnails',
    );
    await thumbDir.create(recursive: true);
    final filePath =
        '${thumbDir.path}${Platform.pathSeparator}thumb_${DateTime.now().microsecondsSinceEpoch}.jpg';
    final file = File(filePath);
    try {
      await _dio.download(
        url,
        filePath,
        options: Options(
          sendTimeout: const Duration(seconds: 15),
          receiveTimeout: const Duration(seconds: 30),
          validateStatus: (status) =>
              status != null && status >= 200 && status < 400,
        ),
      );
      if (!await file.exists() || await file.length() <= 0) {
        throw StateError('Thumbnail download returned an empty file');
      }
      return filePath;
    } catch (_) {
      try {
        if (await file.exists()) await file.delete();
      } catch (cleanupError) {
        debugPrint(
          '[ConversionService] thumbnail cleanup failed: $cleanupError',
        );
      }
      rethrow;
    }
  }

  /// Re-encodes [audioPath] using the engine selected by the native probe.
  Future<String> convert({
    required TrackInfo track,
    required String audioPath,
    required AudioFormat format,
    required String outputFolder,
    String quality = 'High (256kbps)',
    String customOutputFolder = '',
    AudioFormatCapabilities? capabilities,
    String? operationId,
    bool Function()? isCancelled,
    void Function(double progress)? onProgress,
  }) async {
    final support = (capabilities ?? const AudioFormatCapabilities.unknown())
        .supportFor(format);
    if (!support.isAvailable) {
      throw UnsupportedFormatException(format, support.reason);
    }

    return _runSerialized(
      () => switch (support.engine) {
        ConversionEngine.mediaCodec => _convertWithMediaCodec(
          track: track,
          audioPath: audioPath,
          format: format,
          outputFolder: outputFolder,
          customOutputFolder: customOutputFolder,
          bitrate: _bitrateForQuality(quality),
          operationId: operationId,
          isCancelled: isCancelled,
          onProgress: onProgress,
        ),
        ConversionEngine.ffmpeg => _convertWithFfmpeg(
          track: track,
          audioPath: audioPath,
          format: format,
          support: support,
          outputFolder: outputFolder,
          customOutputFolder: customOutputFolder,
          quality: quality,
          operationId: operationId,
          isCancelled: isCancelled,
          onProgress: onProgress,
        ),
        null => throw UnsupportedFormatException(format, support.reason),
      },
      isCancelled: isCancelled,
    );
  }

  Future<T> _runSerialized<T>(
    Future<T> Function() action, {
    bool Function()? isCancelled,
  }) async {
    final waitFor = _conversionTail;
    final release = Completer<void>();
    _conversionTail = waitFor.then<void>((_) => release.future);
    await waitFor;
    try {
      if (isCancelled?.call() == true) {
        throw const ConversionCancelledException();
      }
      return await action();
    } finally {
      if (!release.isCompleted) release.complete();
    }
  }

  Future<String> _convertWithMediaCodec({
    required TrackInfo track,
    required String audioPath,
    required AudioFormat format,
    required String outputFolder,
    required String customOutputFolder,
    required int bitrate,
    String? operationId,
    bool Function()? isCancelled,
    void Function(double progress)? onProgress,
  }) async {
    final dir = await _getOutputDirectory(outputFolder, customOutputFolder);
    await dir.create(recursive: true);
    final outputPath = await _nextAvailablePath(
      dir,
      _outputFileName(track, format),
    );

    final inputFile = File(audioPath);
    if (!await inputFile.exists()) {
      debugPrint(
        '[ConversionService] MediaCodec ABORT — input file missing: $audioPath',
      );
      throw StateError('Input audio not found');
    }
    final inputSize = await inputFile.length();
    if (inputSize <= 0) throw StateError('Input audio is empty');

    final nativeOperationId =
        operationId ??
        'convert_${DateTime.now().microsecondsSinceEpoch}_${++_operationSequence}';
    final sub = _channel.convertProgress
        .where((event) => event.operationId == nativeOperationId)
        .listen((event) {
          onProgress?.call(event.progress.clamp(0.0, 1.0).toDouble());
        });

    late final MediaCodecConvertResult result;
    try {
      result = await _channel
          .convertWithMediaCodec(
            inputPath: audioPath,
            outputPath: outputPath,
            bitrate: bitrate,
            operationId: nativeOperationId,
          )
          .timeout(
            const Duration(minutes: 15),
            onTimeout: () {
              unawaited(_channel.cancelOperation(nativeOperationId));
              throw TimeoutException('MediaCodec conversion timed out');
            },
          );
    } catch (_) {
      if (isCancelled?.call() == true) {
        throw const ConversionCancelledException();
      }
      rethrow;
    } finally {
      await sub.cancel();
    }

    final producedPath = result.outputPath.trim().isEmpty
        ? outputPath
        : result.outputPath;
    final outputFile = File(producedPath);
    final outExists = await outputFile.exists();
    final actualOutSize = outExists ? await outputFile.length() : -1;
    if (result.rc != 0 || !outExists || actualOutSize <= 0) {
      final tail = _tailStderr(result.stderr, 20);
      final msg = StringBuffer(
        'MediaCodec AAC conversion failed (exit ${result.rc}) '
        'for "${track.title}"',
      );
      msg.write(
        outExists
            ? ' — output file is ${actualOutSize}B'
            : ' — output file was not created',
      );
      if (tail.isNotEmpty) msg.write('\n\n$tail');
      throw MediaCodecException(
        message: msg.toString(),
        exitCode: result.rc,
        stderr: result.stderr,
        outputPath: producedPath,
        outputSize: actualOutSize,
      );
    }
    if (actualOutSize > maxOutputBytes) {
      await _deleteIfExists(outputFile);
      throw StateError('The converted output exceeds the 512 MB limit');
    }
    if (isCancelled?.call() == true) {
      await _deleteIfExists(outputFile);
      throw const ConversionCancelledException();
    }
    onProgress?.call(1.0);
    return producedPath;
  }

  Future<String> _convertWithFfmpeg({
    required TrackInfo track,
    required String audioPath,
    required AudioFormat format,
    required AudioFormatCapability support,
    required String outputFolder,
    required String customOutputFolder,
    required String quality,
    String? operationId,
    bool Function()? isCancelled,
    void Function(double progress)? onProgress,
  }) async {
    final encoder = support.encoder;
    final muxer = support.muxer;
    if (support.engine != ConversionEngine.ffmpeg ||
        encoder == null ||
        muxer == null) {
      throw UnsupportedFormatException(format, support.reason);
    }

    final inputFile = File(audioPath);
    if (!await inputFile.exists()) throw StateError('Input audio not found');
    if (await inputFile.length() <= 0) throw StateError('Input audio is empty');

    final dir = await _getOutputDirectory(outputFolder, customOutputFolder);
    await dir.create(recursive: true);
    final outputPath = await _nextAvailablePath(
      dir,
      _outputFileName(track, format),
    );
    final partPath = '$outputPath.part';
    final partFile = File(partPath);
    await _deleteIfExists(partFile);

    final nativeOperationId =
        operationId ??
        'ffmpeg_${DateTime.now().microsecondsSinceEpoch}_${++_operationSequence}';
    final args = buildFfmpegArguments(
      track: track,
      inputPath: audioPath,
      outputPath: partPath,
      format: format,
      support: support,
      quality: quality,
    );
    final totalDuration = track.duration.inMilliseconds > 0
        ? track.duration.inMilliseconds / 1000.0
        : 0.0;
    final sub = _channel.ffmpegProgressEvents
        .where((event) => event.operationId == nativeOperationId)
        .listen((event) {
          final progress = event.progress.clamp(0.0, 1.0).toDouble();
          onProgress?.call(progress);
        });

    late final FfmpegRunResult result;
    try {
      result = await _channel
          .runFFmpegWithProgress(
            args: args,
            totalDuration: totalDuration,
            operationId: nativeOperationId,
          )
          .timeout(
            const Duration(minutes: 15),
            onTimeout: () {
              unawaited(_channel.cancelOperation(nativeOperationId));
              throw TimeoutException('FFmpeg conversion timed out');
            },
          );
    } catch (_) {
      await _deleteIfExists(partFile);
      if (isCancelled?.call() == true) {
        throw const ConversionCancelledException();
      }
      rethrow;
    } finally {
      await sub.cancel();
    }

    if (result.rc != 0) {
      await _deleteIfExists(partFile);
      throw FfmpegException(
        message: 'FFmpeg ${format.label} conversion failed (exit ${result.rc})',
        exitCode: result.rc,
        stderr: result.stderr,
        stdout: result.stdout,
        outputPath: outputPath,
      );
    }

    final partExists = await partFile.exists();
    final partSize = partExists ? await partFile.length() : -1;
    if (!partExists || partSize <= 0) {
      await _deleteIfExists(partFile);
      throw FfmpegException(
        message: 'FFmpeg produced an empty ${format.ext} output',
        exitCode: result.rc,
        stderr: result.stderr,
        stdout: result.stdout,
        outputPath: outputPath,
      );
    }
    if (partSize > maxOutputBytes) {
      await _deleteIfExists(partFile);
      throw StateError('The converted output exceeds the 512 MB limit');
    }
    if (isCancelled?.call() == true) {
      await _deleteIfExists(partFile);
      throw const ConversionCancelledException();
    }

    try {
      if (await File(outputPath).exists()) {
        throw StateError('Output file already exists');
      }
      // Both paths are in the same directory, so rename is atomic on Android.
      await partFile.rename(outputPath);
    } catch (_) {
      await _deleteIfExists(partFile);
      rethrow;
    }

    final outputFile = File(outputPath);
    final outputSize = await outputFile.length();
    if (outputSize <= 0 || outputSize > maxOutputBytes) {
      await _deleteIfExists(outputFile);
      throw StateError('The converted output failed size validation');
    }
    onProgress?.call(1.0);
    return outputPath;
  }

  Future<void> _deleteIfExists(File file) async {
    try {
      if (await file.exists()) await file.delete();
    } catch (error) {
      debugPrint('[ConversionService] output cleanup failed: $error');
    }
  }

  String _outputFileName(TrackInfo track, AudioFormat format) {
    final baseName = _safeFileName(track.title, fallback: 'zenith_audio');
    final idSuffix = _safeFileName(track.videoId, fallback: '');
    final fileName = idSuffix.isEmpty
        ? '$baseName.${format.ext}'
        : '$baseName [$idSuffix].${format.ext}';
    return _truncateFileName(fileName);
  }

  String _safeFileName(String value, {required String fallback}) {
    var sanitized = value
        .replaceAll(RegExp(r'[<>:"/\\|?*\u0000-\u001F]'), '_')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim()
        .replaceAll(RegExp(r'[. ]+$'), '');
    if (sanitized.isEmpty || sanitized == '.' || sanitized == '..') {
      sanitized = fallback;
    }
    return sanitized;
  }

  String _truncateFileName(String fileName) {
    const maxLength = 180;
    if (fileName.length <= maxLength) return fileName;
    final extensionIndex = fileName.lastIndexOf('.');
    final extension = extensionIndex > 0
        ? fileName.substring(extensionIndex)
        : '';
    final stem = fileName.substring(
      0,
      (maxLength - extension.length).clamp(1, maxLength).toInt(),
    );
    return '$stem$extension';
  }

  Future<String> _nextAvailablePath(Directory dir, String fileName) async {
    final separator = Platform.pathSeparator;
    final extensionIndex = fileName.lastIndexOf('.');
    final extension = extensionIndex > 0
        ? fileName.substring(extensionIndex)
        : '';
    final stem = extensionIndex > 0
        ? fileName.substring(0, extensionIndex)
        : fileName;

    for (var attempt = 0; attempt < 1000; attempt++) {
      final suffix = attempt == 0 ? '' : ' ($attempt)';
      final maxStemLength = 180 - extension.length - suffix.length;
      final shortenedStem = stem.length > maxStemLength
          ? stem.substring(0, maxStemLength)
          : stem;
      final candidateName = '$shortenedStem$suffix$extension';
      final candidate = '${dir.path}$separator$candidateName';
      if (!await File(candidate).exists() &&
          !await File('$candidate.part').exists()) {
        return candidate;
      }
    }

    return '${dir.path}$separator${stem}_${DateTime.now().microsecondsSinceEpoch}$extension';
  }

  String _tailStderr(String stderr, int lines) {
    if (stderr.isEmpty) return '';
    final parts = stderr.split('\n').where((l) => l.trim().isNotEmpty).toList();
    if (parts.isEmpty) return '';
    final start = parts.length > lines ? parts.length - lines : 0;
    return parts.sublist(start).join('\n');
  }

  Future<Directory> _getOutputDirectory(
    String folder,
    String customOutputFolder,
  ) async {
    final docsDir = await getApplicationDocumentsDirectory();
    final appDocumentsOutput = Directory(
      '${docsDir.path}${Platform.pathSeparator}Colibry Converter',
    );
    Directory? externalOutput;
    try {
      final externalDir = await getExternalStorageDirectory();
      if (externalDir != null) {
        externalOutput = Directory(
          '${externalDir.path}${Platform.pathSeparator}Music'
          '${Platform.pathSeparator}Colibry Converter',
        );
      }
    } catch (e) {
      debugPrint('[ConversionService] external storage unavailable: $e');
    }

    if (folder == 'Custom' && customOutputFolder.trim().isNotEmpty) {
      final custom = Directory(customOutputFolder.trim()).absolute;
      if (_normalizedPath(
        custom.path,
      ).split(Platform.pathSeparator).contains('..')) {
        throw StateError(
          'Custom output folders cannot contain parent-directory traversal',
        );
      }
      final allowedRoots = <String>[
        docsDir.absolute.path,
        if (externalOutput != null) externalOutput.absolute.path,
      ];
      final customPath = _normalizedPath(custom.path);
      final isPrivate = allowedRoots.any((root) {
        final normalizedRoot = _normalizedPath(root);
        return customPath == normalizedRoot ||
            customPath.startsWith('$normalizedRoot${Platform.pathSeparator}');
      });
      if (!isPrivate) {
        throw StateError(
          'Custom output folders must be inside app-private storage',
        );
      }
      return custom;
    }
    if (folder == 'External Storage' && externalOutput != null) {
      return externalOutput;
    }
    return appDocumentsOutput;
  }

  String _normalizedPath(String path) {
    final normalized = path.replaceAll(
      RegExp(r'[\\/]+'),
      Platform.pathSeparator,
    );
    if (Platform.isWindows) return normalized.toLowerCase();
    return normalized;
  }

  int _bitrateForQuality(String quality) {
    switch (quality) {
      case 'Low (128kbps)':
        return 128000;
      case 'Medium (192kbps)':
        return 192000;
      case 'Lossless':
        return 320000;
      case 'High (256kbps)':
      default:
        return 256000;
    }
  }
}

/// Builds a process-argument vector without shell interpolation.
List<String> buildFfmpegArguments({
  required TrackInfo track,
  required String inputPath,
  required String outputPath,
  required AudioFormat format,
  required AudioFormatCapability support,
  String quality = 'High (256kbps)',
}) {
  final encoder = support.encoder;
  final muxer = support.muxer;
  if (support.engine != ConversionEngine.ffmpeg ||
      encoder == null ||
      muxer == null) {
    throw ArgumentError('A supported FFmpeg capability is required');
  }
  final bitrate = switch (quality) {
    'Low (128kbps)' => 128,
    'Medium (192kbps)' => 192,
    'Lossless' => 320,
    _ => 256,
  };
  final codecArguments = format.profile.ffmpegCodecArguments(
    encoder: encoder,
    muxer: muxer,
    bitrateOverride: bitrate,
  );
  return <String>[
    '-hide_banner',
    '-nostdin',
    '-loglevel',
    'warning',
    '-i',
    inputPath,
    '-map',
    '0:a:0',
    '-vn',
    '-sn',
    '-dn',
    '-map_metadata',
    '-1',
    ...codecArguments,
    '-metadata',
    'title=${_safeMetadata(track.title)}',
    '-metadata',
    'artist=${_safeMetadata(track.author)}',
    '-metadata',
    'album=${_safeMetadata(track.album)}',
    '-progress',
    'pipe:1',
    '-nostats',
    '-y',
    outputPath,
  ];
}

String _safeMetadata(String value) => value
    .replaceAll(RegExp(r'[\u0000-\u001F]'), ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

class UnsupportedFormatException implements Exception {
  final AudioFormat format;
  final String? reason;
  const UnsupportedFormatException(this.format, [this.reason]);

  String get message {
    final detail = reason == null || reason!.isEmpty ? '' : ' ${reason!}.';
    return '${format.label} is not available on this device.$detail';
  }

  @override
  String toString() => message;
}

class FfmpegException implements Exception {
  final String message;
  final int exitCode;
  final String stderr;
  final String stdout;
  final String outputPath;

  const FfmpegException({
    required this.message,
    required this.exitCode,
    required this.stderr,
    this.stdout = '',
    required this.outputPath,
  });

  @override
  String toString() => message;
}

class MediaCodecException implements Exception {
  final String message;
  final int exitCode;
  final String stderr;
  final String outputPath;
  final int outputSize;

  const MediaCodecException({
    required this.message,
    required this.exitCode,
    required this.stderr,
    required this.outputPath,
    required this.outputSize,
  });

  @override
  String toString() => message;
}

class ConversionCancelledException implements Exception {
  const ConversionCancelledException();
}
