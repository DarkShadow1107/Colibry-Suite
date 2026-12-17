import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zenith_converter/services/settings_service.dart';
import 'package:zenith_converter/main.dart';

void main() {
  testWidgets('App renders without errors', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    const channel = MethodChannel('com.colibry.converter/ytdlp');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'getFfmpegInfo') {
            return <String, dynamic>{
              'found': false,
              'size': 0,
              'executable': false,
            };
          }
          return null;
        });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });
    final settings = SettingsService();
    await settings.load();
    await tester.pumpWidget(ZenithConverterApp(settingsService: settings));
    await tester.pump();
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    expect(find.text('Converter'), findsWidgets);
    await tester.pumpWidget(const SizedBox());
  });
}
