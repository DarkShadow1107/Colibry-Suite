import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenith_clock/providers/timer_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('starting another timer does not reset an existing deadline', () {
    var now = DateTime(2026, 10, 21);
    final provider = TimerProvider(now: () => now);
    addTearDown(provider.dispose);
    provider.addTimer('First', 2);
    provider.addTimer('Second', 2);
    final first = provider.timers[0].id;
    final second = provider.timers[1].id;
    provider.startTimer(first);
    now = now.add(const Duration(milliseconds: 750));
    provider.startTimer(second);
    now = now.add(const Duration(milliseconds: 1250));
    provider.tick();
    expect(provider.timers[0].isCompleted, isTrue);
    expect(provider.timers[1].remainingSeconds, 1);
  });

  test('pause and resume preserve the fractional remaining duration', () {
    var now = DateTime(2026, 10, 21);
    final provider = TimerProvider(now: () => now);
    addTearDown(provider.dispose);
    provider.addTimer('Tea', 2);
    final id = provider.timers.single.id;
    provider.startTimer(id);
    now = now.add(const Duration(milliseconds: 750));
    provider.pauseTimer(id);
    now = now.add(const Duration(hours: 1));
    provider.startTimer(id);
    now = now.add(const Duration(milliseconds: 1250));
    provider.tick();
    expect(provider.timers.single.isCompleted, isTrue);
  });

  test('resuming resolves expired timers before showing them', () {
    var now = DateTime(2026, 10, 21);
    final provider = TimerProvider(now: () => now);
    addTearDown(provider.dispose);
    provider.addTimer('Tea', 30);
    provider.startTimer(provider.timers.single.id);
    provider.didChangeAppLifecycleState(AppLifecycleState.paused);
    now = now.add(const Duration(seconds: 45));
    expect(provider.timers.single.isRunning, isTrue);
    provider.didChangeAppLifecycleState(AppLifecycleState.resumed);
    expect(provider.timers.single.isCompleted, isTrue);
    expect(provider.timers.single.remainingSeconds, 0);
  });
}
