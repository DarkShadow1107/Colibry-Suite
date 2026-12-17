import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zenith_converter/models/audio_format.dart';
import 'package:zenith_converter/models/track_info.dart';
import 'package:zenith_converter/services/conversion_service.dart';
import 'package:zenith_converter/services/settings_service.dart';
import 'package:zenith_converter/services/ytdlp_channel.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('format profiles have stable IDs and allowlisted FFmpeg arguments', () {
    expect(AudioFormat.aac256.id, 'aac256');
    expect(AudioFormat.aac256.ext, 'm4a');
    expect(AudioFormat.mp3V0.ext, 'mp3');
    expect(AudioFormat.flac.mimeType, 'audio/flac');
    expect(AudioFormat.wav.profile.encoderCandidates, contains('pcm_s16le'));

    final capabilities = AudioFormatCapabilities(
      known: true,
      mediaCodecAac: false,
      ffmpegAvailable: true,
      encoders: const <String>{
        'libmp3lame',
        'flac',
        'pcm_s16le',
        'libvorbis',
        'libopus',
      },
      muxers: const <String>{'mp3', 'flac', 'wav', 'ogg', 'opus'},
    );
    final mp3 = capabilities.supportFor(AudioFormat.mp3V0);
    expect(mp3.isAvailable, isTrue);
    expect(mp3.engine, ConversionEngine.ffmpeg);
    expect(mp3.encoder, 'libmp3lame');
    expect(
      AudioFormat.mp3V0.profile.ffmpegCodecArguments(
        encoder: mp3.encoder!,
        muxer: mp3.muxer!,
      ),
      containsAll(<String>['-c:a', 'libmp3lame', '-q:a', '0']),
    );
    expect(
      () => AudioFormat.mp3V0.profile.ffmpegCodecArguments(
        encoder: 'libopus',
        muxer: 'mp3',
      ),
      throwsArgumentError,
    );
  });

  test('capability state does not claim missing encoders are supported', () {
    const capabilities = AudioFormatCapabilities(
      known: true,
      mediaCodecAac: true,
      ffmpegAvailable: true,
      encoders: {'flac'},
      muxers: {'flac'},
    );

    expect(
      capabilities.supportFor(AudioFormat.aac256).engine,
      ConversionEngine.mediaCodec,
    );
    final opus = capabilities.supportFor(AudioFormat.opus);
    expect(opus.isAvailable, isFalse);
    expect(opus.reason, contains('libopus'));
  });

  test('legacy format indexes migrate to stable IDs', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'converter_format': AudioFormat.opus.index,
    });
    final settings = SettingsService();

    await settings.load();

    expect(settings.format, AudioFormat.opus);
    final prefs = await settings.prefs;
    expect(prefs.getString('converter_format_id'), 'opus');

    await settings.setFormat(AudioFormat.flac);
    expect(prefs.getString('converter_format_id'), 'flac');
  });

  test(
    'FFmpeg command dispatch uses the selected profile and operation ID',
    () async {
      const channelName = 'com.colibry.converter/ytdlp';
      final calls = <MethodCall>[];
      final channel = const MethodChannel(channelName);
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            calls.add(call);
            if (call.method == 'runFFmpegWithProgress') {
              return <String, dynamic>{'rc': 0, 'stdout': '', 'stderr': ''};
            }
            return null;
          });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null);
      });

      final probe = AudioFormatCapabilities(
        known: true,
        mediaCodecAac: false,
        ffmpegAvailable: true,
        encoders: const {'libmp3lame'},
        muxers: const {'mp3'},
      );
      final support = probe.supportFor(AudioFormat.mp3V0);
      final track = TrackInfo(
        videoId: 'abcdefghijk',
        title: 'A title',
        author: 'An artist',
        album: 'An album',
        duration: const Duration(seconds: 30),
        thumbnailUrl: '',
        url: 'https://www.youtube.com/watch?v=abcdefghijk',
      );
      final args = buildFfmpegArguments(
        track: track,
        inputPath: '/tmp/source.webm',
        outputPath: '/tmp/A title.mp3.part',
        format: AudioFormat.mp3V0,
        support: support,
      );

      expect(args, containsAll(<String>['-c:a', 'libmp3lame', '-q:a', '0']));
      expect(args, contains('title=A title'));
      expect(args.last, endsWith('.mp3.part'));

      final ytdlp = YtdlpChannel();
      await ytdlp.runFFmpegWithProgress(
        args: args,
        totalDuration: 30,
        operationId: 'job-ffmpeg-1',
      );
      ytdlp.dispose();

      final ffmpegCall = calls.singleWhere(
        (call) => call.method == 'runFFmpegWithProgress',
      );
      expect(ffmpegCall.arguments['operationId'], 'job-ffmpeg-1');
    },
  );
}
