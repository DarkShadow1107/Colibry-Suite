import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zenith_browser/models/history_entry.dart';
import 'package:zenith_browser/providers/bookmarks_controller.dart';
import 'package:zenith_browser/providers/history_controller.dart';
import 'package:zenith_browser/providers/settings_controller.dart';
import 'package:zenith_browser/providers/theme_controller.dart';
import 'package:zenith_browser/services/storage_service.dart';
import 'package:zenith_browser/ui/screens/settings_screen.dart';

void main() {
  testWidgets('clear browsing data is reachable and clears local history', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final storage = await StorageService.instance();
    await storage.setHistory([
      HistoryEntry(
        id: 'history-entry',
        url: 'https://example.test/',
        title: 'Example',
        visitedAt: DateTime(2026),
      ),
    ]);
    await storage.setTopSites(['https://example.test/']);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => ThemeController(storage)),
          ChangeNotifierProvider(create: (_) => SettingsController(storage)),
          ChangeNotifierProvider(create: (_) => HistoryController(storage)),
          ChangeNotifierProvider(create: (_) => TopSitesController(storage)),
        ],
        child: const MaterialApp(home: SettingsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    final clearDataEntry = find.text('Clear browsing data');
    await tester.scrollUntilVisible(
      clearDataEntry,
      400,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(clearDataEntry);
    await tester.pumpAndSettle();
    expect(find.text('Clear browsing data'), findsOneWidget);
    await tester.tap(find.text('Clear history and top sites'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('CONFIRM'));
    await tester.pumpAndSettle();

    expect(storage.history, isEmpty);
    expect(storage.topSites, isEmpty);
    expect(find.text('Clear history and top sites'), findsOneWidget);
  });
}
