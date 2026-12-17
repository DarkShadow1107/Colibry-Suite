import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zenith_converter/providers/converter_provider.dart';
import 'package:zenith_converter/services/notification_service.dart';
import 'package:zenith_converter/services/ytdlp_channel.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('conversion history entries round-trip failure metadata', () {
    final entry = HistoryEntry(
      title: 'Track',
      author: 'Artist',
      outputPath: '',
      timestamp: DateTime(2026, 8, 16),
      success: false,
      errorMessage: 'The source is unavailable',
    );

    final restored = HistoryEntry.fromJson(entry.toJson());

    expect(restored?.success, isFalse);
    expect(restored?.errorMessage, 'The source is unavailable');
  });

  test('completion notification IDs are unique and persistent', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});

    final first = await ConversionNotificationService.notificationIdForTesting(
      '/music/first.m4a',
    );
    final second = await ConversionNotificationService.notificationIdForTesting(
      '/music/second.m4a',
    );
    final restored =
        await ConversionNotificationService.notificationIdForTesting(
          '/music/first.m4a',
        );

    expect(first, isNot(second));
    expect(restored, first);
  });

  test('cancellation reaches the native operation channel', () async {
    final calls = <MethodCall>[];
    const channelName = 'com.colibry.converter/ytdlp';
    final channel = const MethodChannel(channelName);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          return true;
        });
    addTearDown(() async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    final ytdlp = YtdlpChannel();
    await ytdlp.cancelOperation('job-1');
    ytdlp.dispose();

    expect(calls.single.method, 'cancelOperation');
    expect(calls.single.arguments['operationId'], 'job-1');
  });
}
