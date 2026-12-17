import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zenith_browser/models/download.dart';
import 'package:zenith_browser/providers/downloads_controller.dart';
import 'package:zenith_browser/services/storage_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'private metadata is memory-only and interrupted transfers recover',
    () async {
      SharedPreferences.setMockInitialValues({});
      final storage = await StorageService.instance();
      await storage.setDownloads([
        DownloadItem(
          id: 'interrupted-download',
          url: 'https://example.test/interrupted.bin',
          filename: 'interrupted.bin',
          savedPath: '/downloads/interrupted.bin',
          createdAt: DateTime(2026),
          status: DownloadStatus.downloading,
          bytesDownloaded: 32,
          bytesTotal: 100,
        ),
      ]);
      final downloads = DownloadsController(storage);

      await downloads.start(
        id: 'private-download',
        url: 'https://example.test/private.bin',
        filename: 'private.bin',
        savedPath: '/private/private.bin',
        isIncognito: true,
      );
      expect(
        downloads.all.where((item) => item.isIncognito).single.id,
        'private-download',
      );
      expect(storage.downloads.single.status, DownloadStatus.failed);
      expect(
        storage.downloads.single.error,
        'Interrupted when Browser closed',
      );
      await downloads.remove('interrupted-download');
      expect(storage.downloads, isEmpty);

      await downloads.start(
        id: 'regular-download',
        url: 'https://example.test/public.bin',
        filename: 'public.bin',
        savedPath: '/downloads/public.bin',
      );
      expect(storage.downloads.map((item) => item.id), ['regular-download']);

      await downloads.update(
        'private-download',
        (item) => item.copyWith(status: DownloadStatus.completed),
      );
      expect(storage.downloads.map((item) => item.id), ['regular-download']);
      await downloads.remove('private-download');

      var cancelled = false;
      downloads.registerCancelHandler('regular-download', () async {
        cancelled = true;
      });
      await downloads.remove('regular-download');
      expect(cancelled, isTrue);
      expect(downloads.all, isEmpty);
      expect(storage.downloads, isEmpty);
    },
  );
}
