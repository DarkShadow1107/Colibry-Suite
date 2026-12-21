import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

/// Creates bounded-size analysis images away from Flutter's UI isolate.
///
/// EXIF histograms, dominant colors, and editor previews should never decode
/// a 20–50 MP original on the frame-producing isolate.
class ImagePreviewService {
  ImagePreviewService._();

  static Future<Uint8List?> downscaleForAnalysis(
    Uint8List bytes, {
    int maxDimension = 1280,
    int quality = 84,
  }) {
    return compute<List<Object>, Uint8List?>(_downscaleImage, <Object>[
      bytes,
      maxDimension,
      quality,
    ]);
  }
}

Uint8List? _downscaleImage(List<Object> args) {
  try {
    final bytes = args[0] as Uint8List;
    final maxDimension = (args[1] as int).clamp(256, 4096);
    final quality = (args[2] as int).clamp(60, 95);
    final source = img.decodeImage(bytes);
    if (source == null) return null;
    final decoded = img.bakeOrientation(source);

    final longest = decoded.width > decoded.height
        ? decoded.width
        : decoded.height;
    if (longest <= maxDimension) return img.encodeJpg(decoded, quality: quality);

    final scale = maxDimension / longest;
    final resized = img.copyResize(
      decoded,
      width: (decoded.width * scale).round().clamp(1, decoded.width),
      height: (decoded.height * scale).round().clamp(1, decoded.height),
      interpolation: img.Interpolation.linear,
    );
    return Uint8List.fromList(img.encodeJpg(resized, quality: quality));
  } catch (_) {
    return null;
  }
}
