import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenith_converter/providers/converter_provider.dart';
import 'package:zenith_converter/services/youtube_service.dart';
import 'package:zenith_converter/services/ytdlp_channel.dart';

class _FakeChannel extends YtdlpChannel {
  final first = Completer<String>();
  final second = Completer<String>();
  final cancelled = <String>[];

  @override
  Future<String> getInfo({required String url, String? operationId}) =>
      url.contains('abcdefghijk') ? first.future : second.future;

  @override
  Future<void> cancelOperation(String operationId) async {
    cancelled.add(operationId);
  }

  @override
  Future<FfmpegCapabilities> getFfmpegCapabilities() async =>
      const FfmpegCapabilities.unknown();

  @override
  Future<FfmpegInfo> getFfmpegInfo() async => const FfmpegInfo(found: false);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('late metadata cannot overwrite a newer analyzed track', () async {
    final channel = _FakeChannel();
    final provider = ConverterProvider(ytdlpChannel: channel);
    addTearDown(provider.dispose);

    final first = provider.analyzeUrl('https://youtu.be/abcdefghijk');
    final second = provider.analyzeUrl('https://youtu.be/lmnopqrstuv');
    channel.second.complete(jsonEncode({'id': 'lmnopqrstuv', 'title': 'New'}));
    await second;
    channel.first.complete(jsonEncode({'id': 'abcdefghijk', 'title': 'Old'}));
    await first;

    expect(channel.cancelled, contains('analysis_1'));
    expect(provider.singleTrackInfo?.title, 'New');
    expect(provider.jobs.single.track.title, 'New');
  });

  test(
    'video and playlist links reject unexpected schemes and credentials',
    () {
      final channel = _FakeChannel();
      addTearDown(channel.dispose);
      final service = YouTubeService(channel);
      expect(service.isValidYouTubeUrl('youtu.be/abcdefghijk'), isTrue);
      expect(
        service.isValidYouTubeUrl('https://youtube.com/playlist?list=PL123'),
        isTrue,
      );
      expect(
        service.isValidYouTubeUrl('ftp://youtube.com/watch?v=abcdefghijk'),
        isFalse,
      );
      expect(
        service.isValidYouTubeUrl(
          'https://user@youtube.com/watch?v=abcdefghijk',
        ),
        isFalse,
      );
      expect(
        service.isValidYouTubeUrl(
          'https://youtube.com.evil.test/watch?v=abcdefghijk',
        ),
        isFalse,
      );
    },
  );
}
