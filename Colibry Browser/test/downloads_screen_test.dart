import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zenith_browser/models/download.dart';
import 'package:zenith_browser/providers/downloads_controller.dart';
import 'package:zenith_browser/providers/theme_controller.dart';
import 'package:zenith_browser/services/storage_service.dart';
import 'package:zenith_browser/ui/screens/downloads_screen.dart';

void main() {
  testWidgets('download history scrolls and includes failed transfers', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final storage = await StorageService.instance();
    await storage.setDownloads([
      for (var index = 0; index < 25; index++)
        DownloadItem(
          id: 'download-$index',
          url: 'https://example.test/file-$index.bin',
          filename: 'file-$index.bin',
          savedPath: '/downloads/file-$index.bin',
          createdAt: DateTime(2026, 1, 1).add(Duration(minutes: index)),
          status: index == 0 ? DownloadStatus.failed : DownloadStatus.completed,
          error: index == 0 ? 'Network connection lost' : null,
          bytesDownloaded: 100,
          bytesTotal: 100,
        ),
    ]);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => ThemeController(storage)),
          ChangeNotifierProvider(create: (_) => DownloadsController(storage)),
        ],
        child: const MaterialApp(home: DownloadsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Downloads'), findsOneWidget);
    expect(find.text('COMPLETED'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.drag(find.byType(ListView), const Offset(0, -2000));
    await tester.pumpAndSettle();
    expect(find.text('HISTORY'), findsOneWidget);
    expect(find.text('Network connection lost'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
