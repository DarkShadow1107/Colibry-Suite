import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenith_keyboard/providers/theme_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('zenith_keyboard/settings');
  final calls = <MethodCall>[];

  setUp(() {
    calls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          return null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('caches the effective theme between changes', () {
    final provider = KeyboardThemeProvider();

    expect(identical(provider.currentTheme, provider.currentTheme), isTrue);

    provider.dispose();
  });

  test(
    'coalesces rapid gradient changes before native synchronization',
    () async {
      final provider = KeyboardThemeProvider();

      final pending = [
        provider.setGradientSettings(angle: 10),
        provider.setGradientSettings(angle: 20),
        provider.setGradientSettings(angle: 30),
      ];
      await Future.wait(pending);

      final preferenceCalls = calls
          .where((call) => call.method == 'setPreference')
          .toList();
      final themeCalls = calls
          .where((call) => call.method == 'setThemeColors')
          .toList();
      expect(preferenceCalls, hasLength(1));
      expect(preferenceCalls.single.arguments, {
        'key': 'gradient_angle',
        'value': 30,
      });
      expect(themeCalls, hasLength(1));
      expect(provider.currentTheme.gradientAngle, 30);

      provider.dispose();
    },
  );
}
