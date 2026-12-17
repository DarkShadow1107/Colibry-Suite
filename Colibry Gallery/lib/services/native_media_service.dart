import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Native MediaStore access via a Kotlin method channel.
///
/// This bypasses the `photo_manager` package and queries MediaStore
/// directly in Kotlin, which is:
///   1. Faster — the OS's on-disk thumbnail cache is always warm.
///   2. More reliable — we query Images and Video tables separately,
///      so OEM-specific "all" bucket bugs don't affect us.
///   3. Simpler — no abstraction layer, no plugin permission dance.
///
/// The Kotlin side lives in `MainActivity.kt` and registers the
/// `"zenith/media"` method channel.
class NativeMediaService {
  static const _channel = MethodChannel('zenith/media');

  static bool canTrash(String id) =>
      id.startsWith('image:') || id.startsWith('video:');

  static Future<void> trimVideo(
    Uri source,
    String name,
    int startMs,
    int endMs, {
    required int rotation,
    required bool keepAudio,
  }) async {
    await _channel.invokeMethod<String>('trimVideo', {
      'source': source.toString(),
      'name': name,
      'startMs': startMs,
      'endMs': endMs,
      'rotation': rotation,
      'keepAudio': keepAudio,
    });
  }

  static Future<List<({String id, String name})>> getTrash() async {
    final rows = await _channel.invokeListMethod<Map>('getTrash') ?? [];
    return rows
        .map((row) => (id: row['id'] as String, name: row['name'] as String))
        .toList(growable: false);
  }

  static Future<bool> setTrashed(List<String> ids, bool trashed) async =>
      await _channel.invokeMethod<bool>('setTrashed', {
        'ids': ids,
        'trashed': trashed,
      }) ??
      false;

  /// Returns `true` if the OS has granted READ_MEDIA_IMAGES /
  /// READ_MEDIA_VIDEO (Android 13+) or READ_EXTERNAL_STORAGE (≤ 12).
  static Future<bool> hasPermission() async {
    try {
      final result = await _channel.invokeMethod<bool>('hasPermission');
      return result ?? false;
    } catch (e) {
      debugPrint('NativeMediaService.hasPermission: $e');
      return false;
    }
  }

  /// Queries MediaStore.Images and MediaStore.Video directly and returns
  /// every image + video on the device as a list of maps.
  ///
  /// Each map has:
  ///   - id            (String — MediaStore _ID, used for thumbnail lookups)
  ///   - path          (String — best-effort file path)
  ///   - name          (String — display name)
  ///   - mimeType      (String)
  ///   - size          (int)
  ///   - dateAdded     (int — milliseconds since epoch)
  ///   - dateModified  (int — milliseconds since epoch)
  ///   - width         (int)
  ///   - height        (int)
  ///   - isVideo       (bool)
  ///   - duration      (int — seconds, 0 for images)
  ///   - relativePath  (String — e.g. "DCIM/Camera/")
  static Future<List<Map<String, dynamic>>> getAllMedia() async {
    try {
      final result = await _channel.invokeMethod<List<dynamic>>('getAllMedia');
      if (result == null) return [];
      return result.cast<Map<String, dynamic>>();
    } catch (e) {
      debugPrint('NativeMediaService.getAllMedia: $e');
      return [];
    }
  }

  /// Returns a JPEG-encoded thumbnail for the given MediaStore [id].
  ///
  /// The OS generates and caches these on-disk, so a warm-cache hit
  /// returns in ~1-5 ms.  Cold generation takes 20-80 ms.
  ///
  /// Set [isVideo] to true for video items (uses the Video thumbnail table).
  static Future<Uint8List?> getThumbnail(
    String id, {
    bool isVideo = false,
    int width = 256,
    int height = 256,
  }) async {
    try {
      final bytes = await _channel.invokeMethod<Uint8List>('getThumbnail', {
        'id': id,
        'isVideo': isVideo,
        'width': width,
        'height': height,
      });
      return bytes;
    } catch (e) {
      debugPrint('NativeMediaService.getThumbnail($id): $e');
      return null;
    }
  }

  /// Returns the full-resolution bytes for the given MediaStore [id].
  /// Used by the editor and the info panel (EXIF / histogram / colours).
  static Future<Uint8List?> getFullImage(
    String id, {
    bool isVideo = false,
  }) async {
    try {
      final bytes = await _channel.invokeMethod<Uint8List>('getFullImage', {
        'id': id,
        'isVideo': isVideo,
      });
      return bytes;
    } catch (e) {
      debugPrint('NativeMediaService.getFullImage($id): $e');
      return null;
    }
  }

  /// Returns the `content://` URI for the given MediaStore [id], used
  /// for sharing via the system share-sheet.
  static Future<String?> getFileUri(String id, {bool isVideo = false}) async {
    try {
      return await _channel.invokeMethod<String>('getFileUri', {
        'id': id,
        'isVideo': isVideo,
      });
    } catch (e) {
      debugPrint('NativeMediaService.getFileUri($id): $e');
      return null;
    }
  }

  /// Copies the content behind a MediaStore `content://` URI to a real
  /// filesystem path.  Returns `true` on success.
  static Future<bool> copyToTempFile(
    String id,
    String tempPath, {
    bool isVideo = false,
  }) async {
    try {
      return await _channel.invokeMethod<bool>('copyToTempFile', {
            'id': id,
            'isVideo': isVideo,
            'tempPath': tempPath,
          }) ??
          false;
    } catch (e) {
      debugPrint('NativeMediaService.copyToTempFile($id): $e');
      return false;
    }
  }
}
