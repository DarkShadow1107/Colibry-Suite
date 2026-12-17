import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenith_clock/providers/clock_provider.dart';
import 'package:zenith_clock/providers/stopwatch_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('clock suspends visual ticks while backgrounded', (tester) async {
    final clock = ClockProvider();
    var notifications = 0;
    clock.addListener(() => notifications++);
    await tester.pump(const Duration(seconds: 1));
    expect(notifications, 1);
    clock.didChangeAppLifecycleState(AppLifecycleState.paused);
    await tester.pump(const Duration(seconds: 3));
    expect(notifications, 1);
    clock.didChangeAppLifecycleState(AppLifecycleState.resumed);
    expect(notifications, 2);
    await tester.pump(const Duration(seconds: 1));
    expect(notifications, 3);
    clock.dispose();
  });

  testWidgets('stopwatch counts background time without periodic updates', (
    tester,
  ) async {
    var now = DateTime(2026);
    final stopwatch = StopwatchProvider(now: () => now);
    addTearDown(stopwatch.dispose);
    var notifications = 0;
    stopwatch.addListener(() => notifications++);
    stopwatch.start();
    now = now.add(const Duration(seconds: 1));
    stopwatch.didChangeAppLifecycleState(AppLifecycleState.paused);
    final count = notifications;
    await tester.pump(const Duration(seconds: 5));
    expect(notifications, count);
    now = now.add(const Duration(seconds: 5));
    stopwatch.didChangeAppLifecycleState(AppLifecycleState.resumed);
    expect(stopwatch.elapsed, const Duration(seconds: 6));
    expect(stopwatch.isRunning, isTrue);
    stopwatch.stop();
  });
}
