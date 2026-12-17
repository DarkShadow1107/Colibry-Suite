import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_phone/main.dart';

void main() {
  testWidgets('Phone app smoke test', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(const PhoneApp());
    await tester.pump(const Duration(seconds: 1));

    // Just verify the app builds without crashing.
    expect(find.byType(PhoneApp), findsOneWidget);
  });
}
