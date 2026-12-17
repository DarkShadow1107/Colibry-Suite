import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenith_gallery/models/media_item.dart';
import 'package:zenith_gallery/models/album.dart';
import 'package:zenith_gallery/providers/gallery_provider.dart';
import 'package:zenith_gallery/services/media_service.dart';
import 'package:zenith_gallery/services/original_bytes_cache.dart';
import 'package:zenith_gallery/services/settings_service.dart';
import 'package:zenith_gallery/services/thumbnail_cache.dart';

MediaItem _item({required String id, required String path, int size = 1}) {
  final date = DateTime.utc(2026, 1, 1);
  return MediaItem(
    id: id,
    path: path,
    name: path.split('/').last,
    type: MediaType.image,
    mimeType: 'image/jpeg',
    size: size,
    modifiedDate: date,
    createdAt: date,
  );
}

class _SlowAlbumsService extends MediaService {
  _SlowAlbumsService(super.settings);
  final albumsReady = Completer<List<Album>>();
  @override
  Future<bool> hasPermission() async => true;
  @override
  Future<List<MediaItem>?> loadMediaCache() async => null;
  @override
  Future<List<MediaItem>> getAllMedia({int pageSize = 200}) async => [
    _item(id: 'image:1', path: '/DCIM/Camera/photo.jpg'),
  ];
  @override
  Future<List<Album>> getAlbums() => albumsReady.future;
  @override
  Future<void> preloadThumbnails(
    Iterable<String> mediaIds, {
    int width = 256,
    int height = 256,
    int quality = 60,
  }) async {}
  @override
  Future<void> saveMediaCache(List<MediaItem> items) async {}
  @override
  Future<void> saveAlbumCache(List<Album> albums) async {}
}

void main() {
  test('fresh media appears before the album query finishes', () async {
    final settings = SettingsService();
    final service = _SlowAlbumsService(settings);
    final provider = GalleryProvider(service, settings);
    addTearDown(provider.dispose);
    final loading = provider.loadMedia();
    await Future<void>.delayed(Duration.zero);
    expect(provider.allMedia.map((item) => item.id), ['image:1']);
    expect(provider.loading, isFalse);
    service.albumsReady.complete([]);
    await loading;
    expect(provider.allMedia, hasLength(1));
  });
  test('storage statistics are reused until the library changes', () async {
    final settings = SettingsService();
    final provider = GalleryProvider(MediaService(settings), settings);
    addTearDown(provider.dispose);
    final first = provider.getStorageStats();
    expect(identical(first, provider.getStorageStats()), isTrue);

    provider.allMedia.add(_item(id: 'one', path: '/one.jpg', size: 128));
    final refreshed = provider.getStorageStats();
    expect(identical(first, refreshed), isFalse);
    expect((await refreshed).totalBytes, 128);
    expect(identical(refreshed, provider.getStorageStats()), isTrue);
  });

  test('native and disk media merge by stable path before adding an item', () {
    final native = _item(
      id: 'image:42',
      path: '/storage/emulated/0/DCIM/Camera/photo.jpg',
      size: 120,
    );
    final diskDuplicate = _item(
      id: 'disk:/storage/emulated/0/DCIM/Camera/photo.jpg',
      path: '/storage/emulated/0/DCIM/Camera/photo.jpg',
      size: 120,
    );
    final diskOnly = _item(
      id: 'disk:/storage/emulated/0/Pictures/other.jpg',
      path: '/storage/emulated/0/Pictures/other.jpg',
    );

    final merged = MediaService.mergeMediaItems(
      [native],
      [diskDuplicate, diskOnly],
    );

    expect(merged.map((item) => item.id), ['image:42', diskOnly.id]);
  });

  test(
    'thumbnail cache does not repopulate after generation invalidation',
    () async {
      final cache = ThumbnailCache.instance;
      cache.clear();
      addTearDown(cache.clear);
      final pending = Completer<Uint8List?>();
      final future = cache.getOrLoad(
        'image:pending',
        128,
        128,
        80,
        () => pending.future,
      );

      cache.clear();
      pending.complete(Uint8List.fromList([1, 2, 3]));
      await future;

      expect(cache.get('image:pending', 128, 128, 80), isNull);
    },
  );

  test(
    'invalidating one thumbnail preserves other in-flight thumbnails',
    () async {
      final cache = ThumbnailCache.instance;
      cache.clear();
      addTearDown(cache.clear);
      final stale = Completer<Uint8List?>();
      final other = Completer<Uint8List?>();
      final staleLoad = cache.getOrLoad(
        'stale',
        128,
        128,
        80,
        () => stale.future,
      );
      final otherLoad = cache.getOrLoad(
        'other',
        128,
        128,
        80,
        () => other.future,
      );
      cache.invalidate('stale');
      await cache.getOrLoad(
        'stale',
        128,
        128,
        80,
        () async => Uint8List.fromList([2]),
      );
      stale.complete(Uint8List.fromList([1]));
      other.complete(Uint8List.fromList([3]));
      await Future.wait([staleLoad, otherLoad]);
      expect(cache.get('stale', 128, 128, 80), [2]);
      expect(cache.get('other', 128, 128, 80), [3]);
    },
  );

  test('original-byte cache drops in-flight data after clear', () async {
    final cache = OriginalBytesCache.instance;
    cache.clear();
    addTearDown(cache.clear);
    final pending = Completer<Uint8List?>();
    final future = cache.getOrLoad('original:pending', () => pending.future);

    cache.clear();
    pending.complete(Uint8List.fromList([1, 2, 3]));
    await future;

    final second = await cache.getOrLoad(
      'original:pending',
      () async => Uint8List.fromList([4]),
    );
    expect(second, [4]);
  });
}
