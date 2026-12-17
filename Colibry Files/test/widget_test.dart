import 'package:flutter_test/flutter_test.dart';
import 'package:zenith_files/main.dart';

void main() {
  testWidgets('App smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const ZenithFilesApp());
    await tester.pump();
  });
}
