import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenith_browser/ui/widgets/granite/granite_view.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'queued navigation replaces the creation URL in one attach command',
    () async {
      const channel = MethodChannel('zenith/granite/gecko/93');
      final calls = <MethodCall>[];
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      final controller = GraniteController();
      addTearDown(controller.dispose);
      await controller.loadUrl('https://new.example');
      controller.setChannel(channel, initialUrl: 'https://old.example');
      await Future<void>.delayed(Duration.zero);
      expect(calls.map((call) => call.method), ['attach']);
      expect((calls.single.arguments as Map)['url'], 'https://new.example');
      expect(controller.currentUrl, 'https://new.example');
      controller.detach();
      expect(controller.isReady, isFalse);
    },
  );
}
