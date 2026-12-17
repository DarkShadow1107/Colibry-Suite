// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:zenith_audio/engine/audio_controller.dart';

import 'package:zenith_audio/main.dart';

void main() {
  testWidgets('Audio App smoke test', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({'onboarding_complete': true});
    GoogleFonts.config.allowRuntimeFetching = false;
    const channel = MethodChannel('com.colibry.audio/audio');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      (_) async => null,
    );
    final controller = AudioController();
    // Build our app and trigger a frame.
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: controller,
        child: const ZenithAudioApp(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));

    // Verify that our main title is displayed.
    expect(find.text('COLIBRY AUDIO'), findsOneWidget);
    final preferences = await SharedPreferences.getInstance();
    final previous = preferences.getStringList('band_gains');
    for (var value = 0; value < 20; value++) {
      controller.setBandGain(0, value / 2);
    }
    await tester.pump(const Duration(milliseconds: 200));
    expect(preferences.getStringList('band_gains'), previous);
    await tester.pump(const Duration(milliseconds: 200));
    expect(double.parse(preferences.getStringList('band_gains')!.first), 9.5);
    await controller.setBandCount(15);
    expect(controller.currentPreset, 'Custom');
    expect(controller.bandGains, hasLength(15));
    expect(controller.bandGains.first, 9.5);
    controller.applyPreset('Rock');
    await controller.setBandCount(10);
    expect(controller.currentPreset, 'Rock');
    expect(controller.bandGains, controller.presets['Rock']);
    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
    await tester.pump(const Duration(milliseconds: 500));
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      null,
    );
  });
}
