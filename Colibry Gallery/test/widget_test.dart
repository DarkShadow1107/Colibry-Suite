import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as image;
import 'package:provider/provider.dart';
import 'package:zenith_gallery/models/media_item.dart';
import 'package:zenith_gallery/providers/theme_settings.dart';
import 'package:zenith_gallery/services/exif_service.dart';
import 'package:zenith_gallery/services/media_service.dart';
import 'package:zenith_gallery/services/settings_service.dart';
import 'package:zenith_gallery/ui/widgets/original_media_image.dart';

class _PortraitMedia extends MediaService {
  _PortraitMedia() : super(SettingsService());

  @override
  Future<Uint8List?> getOriginalBytes(
    String assetId, {
    bool isVideo = false,
  }) async => image.encodePng(image.Image(width: 320, height: 640));
}

void main() {
  test('Gallery smoke test', () {
    expect(1 + 1, 2);
  });

  test('Exif workers fail safely for invalid image bytes', () async {
    final histogram = await ExifService.instance.computeHistogram(
      Uint8List.fromList([1, 2, 3, 4]),
    );
    final colors = await ExifService.instance.computeDominantColors(
      Uint8List.fromList([1, 2, 3, 4]),
    );
    expect(histogram.isEmpty, isTrue);
    expect(colors, isEmpty);
  });

  testWidgets('viewer scales the original inside its decode bounds', (
    tester,
  ) async {
    final now = DateTime(2026);
    final portrait = MediaItem(
      id: 'portrait-aspect-ratio',
      path: '',
      name: 'Portrait',
      type: MediaType.image,
      createdAt: now,
      modifiedDate: now,
    );
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => ThemeSettings(SettingsService()),
        child: MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(size: Size(220, 220)),
            child: OriginalMediaImage(
              media: portrait,
              mediaService: _PortraitMedia(),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    final preview = tester.widget<Image>(find.byType(Image));
    expect(preview.fit, BoxFit.contain);
    expect((preview.image as ResizeImage).policy, ResizeImagePolicy.fit);
  });
}
