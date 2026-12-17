import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:zenith_keyboard/app.dart';
import 'package:zenith_keyboard/providers/clipboard_provider.dart';
import 'package:zenith_keyboard/providers/theme_provider.dart';
import 'package:zenith_keyboard/services/clipboard_service.dart';

void main() {
  testWidgets('App renders', (WidgetTester tester) async {
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => ClipboardProvider()),
          ChangeNotifierProvider(create: (_) => KeyboardThemeProvider()),
          Provider.value(value: ClipboardService()),
        ],
        child: const KeyboardApp(),
      ),
    );
    await tester.pump();
    expect(find.text('Keyboard'), findsOneWidget);
  });
}
