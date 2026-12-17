import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:zenith_files/services/trash_service.dart';

void main() {
  late Directory root;
  late Directory trash;
  setUp(() async {
    root = await Directory.systemTemp.createTemp('colibry_trash_');
    trash = await Directory(p.join(root.path, '.trash')).create();
    TrashService.setRootForTesting(trash);
  });
  tearDown(() async {
    TrashService.setRootForTesting(null);
    await root.delete(recursive: true);
  });

  test(
    'first moves without an index survive reload and collision-safe undo',
    () async {
      final file = await File(
        p.join(root.path, 'note.txt'),
      ).writeAsString('original');
      final folder = await Directory(p.join(root.path, 'photos')).create();
      await File(p.join(folder.path, 'picture')).writeAsString('bytes');
      await Future.wait([file.path, folder.path].map(TrashService.moveToTrash));
      expect(await file.exists(), isFalse);
      final entries = await TrashService.list();
      expect(entries, hasLength(2));
      await file.writeAsString('replacement');
      for (final entry in entries) {
        expect(await TrashService.restore(entry), isNotNull);
      }
      expect(
        await File(p.join(root.path, 'note (1).txt')).readAsString(),
        'original',
      );
      expect(await file.readAsString(), 'replacement');
      expect(
        await File(p.join(folder.path, 'picture')).readAsString(),
        'bytes',
      );
      expect(await TrashService.list(), isEmpty);
    },
  );

  test(
    'legacy payloads without metadata survive expiry and corrupt index',
    () async {
      final dir = await Directory(p.join(trash.path, '123-abc')).create();
      await File(p.join(dir.path, 'lost.txt')).writeAsString('keep');
      final index = await File(
        p.join(trash.path, 'index.json'),
      ).writeAsString('[');
      expect(await TrashService.purgeExpired(0), 0);
      final recovered = (await TrashService.list()).single;
      expect(recovered.recovered, isTrue);
      expect(recovered.name, 'lost.txt');
      final legacy = {
        ...recovered.toJson(),
        'originalPath': p.join(root.path, 'lost.txt'),
      };
      await index.writeAsString(jsonEncode([legacy]));
      final restored = await TrashService.restore(
        (await TrashService.list()).single,
      );
      expect(await File(restored!).readAsString(), 'keep');
      expect(await TrashService.list(), isEmpty);
    },
  );

  test('failure to create the trash record leaves the source intact', () async {
    final file = await File(
      p.join(root.path, 'note.txt'),
    ).writeAsString('original');
    await trash.delete();
    await File(trash.path).create();
    expect(await TrashService.moveToTrash(file.path), isNull);
    expect(await file.readAsString(), 'original');
  });
}
