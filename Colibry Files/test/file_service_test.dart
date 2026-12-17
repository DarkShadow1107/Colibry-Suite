import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zenith_files/providers/file_provider.dart';
import 'package:zenith_files/services/settings_service.dart';
import 'package:zenith_files/services/file_service.dart';

void main() {
  late Directory root;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('zenith_files_test_');
    SharedPreferences.setMockInitialValues({'zenith_files_show_hidden': false});
  });

  tearDown(() async {
    if (await root.exists()) await root.delete(recursive: true);
  });

  test(
    'directory listing is metadata-safe and honors hidden visibility',
    () async {
      await File(p.join(root.path, 'visible.txt')).writeAsString('ok');
      await File(p.join(root.path, '.hidden.txt')).writeAsString('hidden');

      final visible = await FileService.listDirectory(root.path);
      final withHidden = await FileService.listDirectory(
        root.path,
        showHidden: true,
      );

      expect(visible.map((item) => item.name), contains('visible.txt'));
      expect(visible.map((item) => item.name), isNot(contains('.hidden.txt')));
      expect(withHidden.map((item) => item.name), contains('.hidden.txt'));
    },
  );

  test(
    'file operations reject path traversal and avoid copy collisions',
    () async {
      final source = File(p.join(root.path, 'note.txt'));
      await source.writeAsString('hello');

      expect(await FileService.createFolder(root.path, '../outside'), isFalse);
      expect(
        await FileService.renameFile(source.path, '../escape.txt'),
        isFalse,
      );
      expect(await FileService.copyFile(source.path, root.path), isTrue);
      expect(await File(p.join(root.path, 'note (1).txt')).exists(), isTrue);
    },
  );

  test(
    'directory copies reject a descendant destination before creating it',
    () async {
      final source = Directory(p.join(root.path, 'source'))
        ..createSync(recursive: true);
      await File(p.join(source.path, 'note.txt')).writeAsString('hello');
      final descendant = p.join(source.path, 'nested');

      expect(await FileService.copyDirectory(source.path, descendant), isFalse);
      expect(await Directory(descendant).exists(), isFalse);
    },
  );

  test('archive extraction blocks traversal entries', () async {
    final archive = Archive()
      ..addFile(ArchiveFile('../escape.txt', 4, [1, 2, 3, 4]));
    final zipBytes = ZipEncoder().encode(archive);
    final zipPath = p.join(root.path, 'unsafe.zip');
    await File(zipPath).writeAsBytes(zipBytes);

    final result = await FileService.extractArchive(
      zipPath,
      p.join(root.path, 'extracted'),
    );

    expect(result, isFalse);
    expect(await File(p.join(root.path, 'escape.txt')).exists(), isFalse);
  });

  test('archive extraction refuses symbolic links', () async {
    final archive = Archive()
      ..addFile(ArchiveFile.symlink('linked.txt', '../outside.txt'));
    final tarBytes = TarEncoder().encode(archive);
    final tarPath = p.join(root.path, 'symlink.tar');
    await File(tarPath).writeAsBytes(tarBytes);

    final result = await FileService.extractArchive(
      tarPath,
      p.join(root.path, 'symlink-extracted'),
    );

    expect(result, isFalse);
  });

  test('tar extraction streams file contents and stays contained', () async {
    final archive = Archive()
      ..addFile(ArchiveFile('folder/file.txt', 5, [104, 101, 108, 108, 111]));
    final tarPath = p.join(root.path, 'content.tar');
    await File(tarPath).writeAsBytes(TarEncoder().encode(archive));

    final destination = p.join(root.path, 'tar-extracted');
    expect(await FileService.extractArchive(tarPath, destination), isTrue);
    expect(
      await File(p.join(destination, 'folder', 'file.txt')).readAsString(),
      'hello',
    );
  });

  test(
    'compression writes an archive without buffering the whole selection',
    () async {
      final sourceDir = Directory(p.join(root.path, 'source'))
        ..createSync(recursive: true);
      await File(p.join(sourceDir.path, 'note.txt')).writeAsString('hello');
      final zipPath = p.join(root.path, 'streamed.zip');

      expect(
        await FileService.compressFiles([sourceDir.path], zipPath),
        isTrue,
      );
      final extracted = p.join(root.path, 'compressed-extracted');
      expect(await FileService.extractArchive(zipPath, extracted), isTrue);
      expect(
        await File(
          p.join(extracted, p.basename(sourceDir.path), 'note.txt'),
        ).readAsString(),
        'hello',
      );
    },
  );

  test('cancelled filesystem searches do not start a recursive scan', () async {
    final token = FileOperationToken()..cancel();

    final results = await FileService.searchFiles(
      root.path,
      'anything',
      token: token,
    );

    expect(results, isEmpty);
  });

  test('scan budgets stop recursive work at a bounded limit', () {
    final budget = FileScanBudget(maxDirectories: 1, maxEntries: 1);

    expect(budget.enterDirectory(null), isTrue);
    expect(budget.enterDirectory(null), isFalse);
    expect(budget.visitEntry(null), isTrue);
    expect(budget.visitEntry(null), isFalse);
    expect(budget.truncated, isTrue);
  });

  test('compression names are single safe ZIP filenames', () {
    expect(FileService.normalizeCompressionName('photos'), 'photos.zip');
    expect(FileService.normalizeCompressionName('photos.zip'), 'photos.zip');
    expect(FileService.normalizeCompressionName('../photos'), isNull);
    expect(FileService.normalizeCompressionName('folder/photos'), isNull);
    expect(FileService.normalizeCompressionName('.zip'), isNull);
  });

  test('mutating through a symbolic-link parent is refused', () async {
    final outside = await Directory.systemTemp.createTemp(
      'zenith_files_link_target_',
    );
    addTearDown(() async {
      if (await outside.exists()) await outside.delete(recursive: true);
    });

    final link = Link(p.join(root.path, 'linked-parent'));
    try {
      await link.create(outside.path);
    } on FileSystemException {
      // Some Windows test environments do not grant symlink creation.
      return;
    }

    expect(await FileService.createFile(link.path, 'escape.txt'), isFalse);
    expect(await File(p.join(outside.path, 'escape.txt')).exists(), isFalse);
  });

  test('refresh keeps the last good directory snapshot on failure', () async {
    await File(p.join(root.path, 'kept.txt')).writeAsString('content');
    SharedPreferences.setMockInitialValues({
      'zenith_files_last_path': root.path,
      'zenith_files_show_hidden': false,
    });
    final provider = FileProvider(SettingsService());
    addTearDown(provider.dispose);

    await provider.loadSettings();
    await provider.loadDirectory(root.path);
    expect(provider.files.map((item) => item.name), contains('kept.txt'));

    await root.delete(recursive: true);
    await provider.refresh();

    expect(provider.files.map((item) => item.name), contains('kept.txt'));
    expect(provider.lastError, isNotNull);
  });

  test('category scans honor the hidden-file setting', () async {
    final hidden = File(p.join(root.path, '.secret.txt'));
    await hidden.writeAsString('hidden');
    final settings = SettingsService();
    final provider = FileProvider(settings);
    addTearDown(provider.dispose);
    await provider.loadSettings();

    final visible = await provider.getFilesByCategory(
      'documents',
      basePaths: [root.path],
    );
    expect(visible.map((item) => item.name), isNot(contains('.secret.txt')));

    await provider.toggleHidden();
    final withHidden = await provider.getFilesByCategory(
      'documents',
      basePaths: [root.path],
    );
    expect(withHidden.map((item) => item.name), contains('.secret.txt'));
  });
}
