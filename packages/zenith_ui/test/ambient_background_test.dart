import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenith_ui/zenith_ui.dart';

void main() {
  Widget backdrop({bool still = false, bool reduced = false}) => MaterialApp(
    home: SizedBox.expand(
      child: ZenithAmbientBackground(
        background: Colors.black,
        primary: Colors.blue,
        secondary: Colors.pink,
        tertiary: Colors.teal,
        static: still,
        reduceMotion: reduced,
        child: const Center(child: Text('Foreground')),
      ),
    ),
  );

  testWidgets('static and reduced-motion backgrounds settle without tickers', (
    tester,
  ) async {
    await tester.pumpWidget(backdrop(still: true));
    await tester.pumpAndSettle();
    expect(tester.binding.hasScheduledFrame, isFalse);
    await tester.pumpWidget(backdrop(reduced: true));
    await tester.pumpAndSettle();
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('decorative animation stops in background and resumes', (
    tester,
  ) async {
    await tester.pumpWidget(backdrop());
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.binding.hasScheduledFrame, isTrue);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pumpAndSettle();
    expect(tester.binding.hasScheduledFrame, isFalse);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.binding.hasScheduledFrame, isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
