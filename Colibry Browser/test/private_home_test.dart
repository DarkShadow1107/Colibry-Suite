import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:zenith_browser/models/bookmark.dart';
import 'package:zenith_browser/models/history_entry.dart';
import 'package:zenith_browser/providers/bookmarks_controller.dart';
import 'package:zenith_browser/providers/history_controller.dart';
import 'package:zenith_browser/providers/settings_controller.dart';
import 'package:zenith_browser/providers/theme_controller.dart';
import 'package:zenith_browser/services/storage_service.dart';
import 'package:zenith_browser/ui/screens/home_screen.dart';

void main() {
  testWidgets('private home hides saved browsing data', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final storage = await StorageService.instance();
    await storage.setBookmarks([
      Bookmark(
        id: 'bookmark-1',
        title: 'Saved work page',
        url: 'https://work.example.test',
        createdAt: DateTime(2026),
      ),
    ]);
    await storage.setHistory([
      HistoryEntry(
        id: 'history-1',
        title: 'Recent work page',
        url: 'https://recent.example.test',
        visitedAt: DateTime(2026),
      ),
    ]);
    await storage.setTopSites(['https://top.example.test']);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => ThemeController(storage)),
          ChangeNotifierProvider(create: (_) => SettingsController(storage)),
          ChangeNotifierProvider(create: (_) => TopSitesController(storage)),
          ChangeNotifierProvider(create: (_) => BookmarksController(storage)),
          ChangeNotifierProvider(create: (_) => HistoryController(storage)),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: HomeScreen(isIncognito: true, onSubmit: _ignoreSubmit),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Private browsing'), findsOneWidget);
    expect(find.textContaining('kept out of browser history'), findsOneWidget);
    expect(find.text('QUICK ACCESS'), findsNothing);
    expect(find.text('BOOKMARKS'), findsNothing);
    expect(find.text('RECENT'), findsNothing);
    expect(find.text('Saved work page'), findsNothing);
    expect(find.text('Recent work page'), findsNothing);
    expect(find.text('top.example.test'), findsNothing);
  });
}

void _ignoreSubmit(String _) {}
