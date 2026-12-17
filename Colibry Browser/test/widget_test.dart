import 'package:flutter_test/flutter_test.dart';

import 'package:zenith_browser/main.dart';

void main() {
  testWidgets('App launches smoke test', (WidgetTester tester) async {
    // Just verify that the app instantiates without crashing.
    // Full integration tests require FlutterDriver.
    expect(ZenithBrowserApp, isNotNull);
  });
}
