import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zenith_pdf/services/storage_service.dart';

void main() {
  test('storage filters oversized recent paths and bookmark pages', () async {
    SharedPreferences.setMockInitialValues({
      'zp_recent': <String>['', 'ok.pdf', 'x' * 5000],
      'zp_bookmarks': jsonEncode({
        'ok.pdf': <int>[0, -1, 2, 1000000],
        '': <int>[1],
      }),
    });

    final storage = await StorageService.instance();
    expect(storage.recent, ['ok.pdf']);
    expect(storage.bookmarks, {
      'ok.pdf': [0, 2],
    });
    final uri = 'content://documents/document/primary%3ABook.pdf';
    expect(storage.readingPage(uri), 0);
    await storage.saveReadingPage(uri, 15);
    await storage.saveReadingPage('other.pdf', 3);
    await storage.saveReadingPage(uri, 18);
    expect(storage.readingPage(uri), 18);
    expect(storage.readingPage('other.pdf'), 3);
    await storage.clearReadingPages();
    expect(storage.readingPage(uri), 0);
    expect(storage.recent, ['ok.pdf']);
  });
}
