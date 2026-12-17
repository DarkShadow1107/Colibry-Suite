import 'package:exif/exif.dart';
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:photo_manager/photo_manager.dart';

import '../models/exif_metadata.dart';

class ExifService {
  ExifService._();
  static final ExifService instance = ExifService._();

  Future<ExifMetadata?> readForAsset(AssetEntity entity) async {
    if (entity.type != AssetType.image) return null;
    try {
      final bytes = await entity.originBytes;
      if (bytes == null || bytes.isEmpty) return null;
      return await readFromBytes(bytes);
    } catch (e) {
      debugPrint('ExifService: readForAsset failed: $e');
      return null;
    }
  }

  Future<ExifMetadata> readFromBytes(Uint8List bytes) async {
    try {
      final tags = await readExifFromBytes(bytes);
      if (tags.isEmpty) return const ExifMetadata();

      String printable(String key) {
        final v = tags[key]?.printable;
        if (v == null) return '';
        return v.trim();
      }

      int? firstInt(String key) {
        final tag = tags[key];
        if (tag == null) return null;
        try {
          return tag.values.firstAsInt();
        } catch (_) {
          final p = tag.printable.trim();
          if (p.isEmpty) return null;
          return int.tryParse(p.split('/').first.trim());
        }
      }

      double? parseDouble(String s) {
        if (s.isEmpty) return null;
        if (s.contains('/')) {
          final f = s.split('/');
          if (f.length != 2) return null;
          final n = double.tryParse(f[0].trim());
          final d = double.tryParse(f[1].trim());
          if (n == null || d == null || d == 0) return null;
          return n / d;
        }
        return double.tryParse(s);
      }

      String? ratioPrintable(String key) {
        final tag = tags[key];
        if (tag is IfdTag) {
          final vals = tag.values;
          if (vals is IfdRatios && vals.ratios.isNotEmpty) {
            return vals.ratios.first.toString();
          }
        }
        final p = printable(key);
        return p.isEmpty ? null : p;
      }

      // Exposure & ISO
      final iso =
          firstInt('EXIF ISOSpeedRatings') ??
          firstInt('EXIF PhotographicSensitivity') ??
          firstInt('ISOSpeedRatings');
      final isoExpansion =
          firstInt('EXIF ISOSpeed') ??
          firstInt('EXIF SensitivityType') ??
          firstInt('EXIF RecommendedExposureIndex');

      // Lens
      final focal35 =
          firstInt('EXIF FocalLengthIn35mmFilm') ??
          firstInt('FocalLengthIn35mmFilm') ??
          firstInt('EXIF FocalLengthIn35mmFormat');

      // Orientation
      final orientation =
          firstInt('Image Orientation') ?? firstInt('Orientation');

      // Flash
      final flash = firstInt('EXIF Flash') ?? firstInt('Flash');
      final flashEnergy = firstInt('EXIF FlashEnergy');

      // WB / metering / focus
      final whiteBalance =
          firstInt('EXIF WhiteBalance') ?? firstInt('WhiteBalanceMode');
      final metering =
          firstInt('EXIF MeteringMode') ?? firstInt('MeteringMode');
      final scene =
          firstInt('EXIF SceneCaptureType') ?? firstInt('SceneCaptureType');
      final sceneType = firstInt('EXIF SceneType');
      final light = firstInt('EXIF LightSource') ?? firstInt('LightSource');
      final resolutionUnit =
          firstInt('Image ResolutionUnit') ?? firstInt('ResolutionUnit');
      final colorSpace = firstInt('EXIF ColorSpace') ?? firstInt('ColorSpace');
      final focusMode = firstInt('EXIF FocusMode') ?? firstInt('FocusMode');
      final afPointsUsed =
          firstInt('EXIF AFPointsUsed') ?? firstInt('AFPointsUsed');

      // Exposure extensions
      final exposureProgram = firstInt('EXIF ExposureProgram');
      final exposureMode = firstInt('EXIF ExposureMode');
      final gainControl = firstInt('EXIF GainControl');
      final contrast = firstInt('EXIF Contrast');
      final saturation = firstInt('EXIF Saturation');
      final sharpness = firstInt('EXIF Sharpness');
      final customRendered = firstInt('EXIF CustomRendered');
      final fileSource = firstInt('EXIF FileSource');
      final photometricInterpretation = firstInt(
        'Image PhotometricInterpretation',
      );
      final bitsPerSample = firstInt('Image BitsPerSample');
      final samplesPerPixel = firstInt('Image SamplesPerPixel');
      final exifImageWidth =
          firstInt('EXIF ExifImageWidth') ?? firstInt('ExifImageWidth');
      final exifImageHeight =
          firstInt('EXIF ExifImageHeight') ?? firstInt('ExifImageHeight');

      // GPS
      final latRaw = ratioPrintable('GPS GPSLatitude');
      final lonRaw = ratioPrintable('GPS GPSLongitude');
      final latRef = printable('GPS GPSLatitudeRef').toUpperCase();
      final lonRef = printable('GPS GPSLongitudeRef').toUpperCase();

      double? lat = _dmsToDecimal(latRaw);
      double? lon = _dmsToDecimal(lonRaw);
      if (lat != null && latRef == 'S') lat = -lat;
      if (lon != null && lonRef == 'W') lon = -lon;

      double? alt;
      final altRaw = ratioPrintable('GPS GPSAltitude');
      if (altRaw != null && altRaw.isNotEmpty) {
        final parsed = parseDouble(altRaw);
        if (parsed != null) {
          final altRef = printable('GPS GPSAltitudeRef');
          alt = altRef == '1' ? -parsed : parsed;
        }
      }

      double? xRes = parseDouble(printable('Image XResolution'));
      double? yRes = parseDouble(printable('Image YResolution'));

      // Pixel dims
      double? width;
      double? height;
      if (exifImageWidth != null && exifImageHeight != null) {
        width = exifImageWidth.toDouble();
        height = exifImageHeight.toDouble();
      } else {
        final pw = firstInt('Image ImageWidth');
        final ph = firstInt('Image ImageLength');
        if (pw != null && ph != null) {
          width = pw.toDouble();
          height = ph.toDouble();
        }
      }

      String friendlyShutter(String s) {
        if (s.isEmpty) return '';
        final d = parseDouble(s);
        if (d == null) return s;
        if (d >= 1) {
          return '${d.toStringAsFixed(1)}s';
        }
        if (d > 0) {
          return '1/${(1 / d).round()}s';
        }
        return s;
      }

      String friendlyAperture(String s) {
        if (s.isEmpty) return '';
        final d = parseDouble(s);
        if (d == null) return s;
        return 'f/${d.toStringAsFixed(1)}';
      }

      String friendlyFocal(String s) {
        if (s.isEmpty) return '';
        final d = parseDouble(s);
        if (d == null) return s;
        return '${d.toStringAsFixed(2)}mm';
      }

      String friendlyEv(String s) {
        if (s.isEmpty) return '';
        final d = parseDouble(s);
        if (d == null) return s;
        return '${d >= 0 ? '+' : ''}${d.toStringAsFixed(1)} EV';
      }

      String friendlyDistance(String s) {
        if (s.isEmpty) return '';
        final d = parseDouble(s);
        if (d == null) return s;
        if (d < 1) return '${(d * 100).toStringAsFixed(0)} cm';
        if (d < 1000) return '${d.toStringAsFixed(2)} m';
        return '${(d / 1000).toStringAsFixed(2)} km';
      }

      String friendlyDirection(String s) {
        if (s.isEmpty) return '';
        final d = parseDouble(s);
        if (d == null) return s;
        return '${d.toStringAsFixed(1)}°';
      }

      String friendlyBytes(int? b) {
        if (b == null || b <= 0) return '';
        if (b < 1024) return b.toString();
        return (b / 1024).toStringAsFixed(1);
      }

      return ExifMetadata(
        // Device
        make: printable('Image Make'),
        model: printable('Image Model'),
        modelAlias: printable('EXIF ModelAlias'),
        bodySerialNumber: printable('EXIF BodySerialNumber'),
        cameraOwnerName: printable('EXIF CameraOwnerName'),
        software: printable('Image Software'),
        firmwareVersion: printable('EXIF FirmwareVersion'),
        artist: printable('Image Artist'),
        copyright: printable('Image Copyright'),
        // Lens
        lensMake: printable('EXIF LensMake'),
        lensModel: printable('EXIF LensModel').isNotEmpty
            ? printable('EXIF LensModel')
            : printable('EXIF Lens'),
        lensSerialNumber: printable('EXIF LensSerialNumber'),
        lensSpecification: printable('EXIF LensSpecification'),
        // Dates
        dateTime: printable('Image DateTime'),
        dateTimeOriginal: printable('EXIF DateTimeOriginal').isNotEmpty
            ? printable('EXIF DateTimeOriginal')
            : printable('EXIF DateTime'),
        dateTimeDigitized: printable('EXIF DateTimeDigitized'),
        subSecTime: printable('EXIF SubSecTime'),
        subSecTimeOriginal: printable('EXIF SubSecTimeOriginal'),
        offsetTime: printable('EXIF OffsetTime'),
        offsetTimeOriginal: printable('EXIF OffsetTimeOriginal'),
        // Exposure
        iso: iso,
        isoExpansion: isoExpansion,
        shutterSpeed: friendlyShutter(
          ratioPrintable('EXIF ExposureTime') ??
              ratioPrintable('ExposureTime') ??
              '',
        ),
        aperture: friendlyAperture(
          ratioPrintable('EXIF FNumber') ?? ratioPrintable('FNumber') ?? '',
        ),
        exposureBias: friendlyEv(
          ratioPrintable('EXIF ExposureBiasValue') ??
              ratioPrintable('ExposureBiasValue') ??
              '',
        ),
        exposureProgram: ExifMetadata.exposureProgramToString(exposureProgram),
        exposureProgramCode: exposureProgram,
        exposureMode: ExifMetadata.exposureModeToString(exposureMode),
        exposureModeCode: exposureMode,
        meteringMode: ExifMetadata.meteringModeToString(metering),
        meteringModeCode: metering,
        gainControl: ExifMetadata.gainControlToString(gainControl),
        gainControlCode: gainControl,
        contrast: ExifMetadata.contrastToString(contrast),
        contrastCode: contrast,
        saturation: ExifMetadata.saturationToString(saturation),
        saturationCode: saturation,
        sharpness: ExifMetadata.sharpnessToString(sharpness),
        sharpnessCode: sharpness,
        digitalZoomRatio:
            ratioPrintable('EXIF DigitalZoomRatio') ??
            ratioPrintable('DigitalZoomRatio') ??
            '',
        // Lens
        focalLength: friendlyFocal(
          ratioPrintable('EXIF FocalLength') ??
              ratioPrintable('FocalLength') ??
              '',
        ),
        focalLength35mm: focal35,
        subjectDistance: friendlyDistance(
          ratioPrintable('EXIF SubjectDistance') ?? '',
        ),
        subjectDistanceRange: printable('EXIF SubjectDistanceRange'),
        // Flash
        flash: flash,
        flashDescription: ExifMetadata.flashToString(flash),
        flashEnergy: flashEnergy,
        flashEnergyText: friendlyBytes(flashEnergy),
        spatialFrequencyResponse: firstInt('EXIF SpatialFrequencyResponse'),
        // WB / color
        whiteBalance: whiteBalance,
        whiteBalanceDescription: ExifMetadata.whiteBalanceToString(
          whiteBalance,
        ),
        lightSource: light,
        lightSourceDescription: ExifMetadata.lightSourceToString(light),
        colorSpace: colorSpace,
        colorSpaceDescription: ExifMetadata.colorSpaceToString(colorSpace),
        photometricInterpretation: photometricInterpretation,
        bitsPerSample: bitsPerSample,
        samplesPerPixel: samplesPerPixel,
        customRendered: ExifMetadata.customRenderedToString(customRendered),
        customRenderedCode: customRendered,
        // Scene / focus
        sceneCaptureType: scene,
        sceneCaptureTypeDescription: ExifMetadata.sceneCaptureToString(scene),
        sceneType: sceneType,
        sceneTypeDescription: ExifMetadata.sceneTypeToString(sceneType),
        focusMode: focusMode,
        focusModeDescription: ExifMetadata.focusModeToString(focusMode, null),
        afPoint: printable('EXIF AFPoint'),
        afPointsUsed: afPointsUsed,
        subjectArea: printable('EXIF SubjectArea'),
        subjectLocation: printable('EXIF SubjectLocation'),
        // Image
        orientation: orientation,
        orientationDescription: ExifMetadata.orientationToString(orientation),
        pixelWidth: width,
        pixelHeight: height,
        exifImageWidth: exifImageWidth,
        exifImageHeight: exifImageHeight,
        resolutionUnit: resolutionUnit,
        resolutionUnitDescription: ExifMetadata.resolutionUnitToString(
          resolutionUnit,
        ),
        xResolution: xRes,
        yResolution: yRes,
        // GPS
        gpsLatitude: lat,
        gpsLongitude: lon,
        gpsAltitude: alt,
        gpsAltitudeRef: printable('GPS GPSAltitudeRef'),
        gpsImgDirection: friendlyDirection(
          ratioPrintable('GPS GPSImgDirection') ?? '',
        ),
        gpsImgDirectionRef: printable('GPS GPSImgDirectionRef'),
        gpsDestBearing: friendlyDirection(
          ratioPrintable('GPS GPSDestBearing') ?? '',
        ),
        gpsDestBearingRef: printable('GPS GPSDestBearingRef'),
        gpsDateStamp: printable('GPS GPSDateStamp'),
        gpsTimeStamp: printable('GPS GPSTimeStamp'),
        gpsProcessingMethod: printable('GPS GPSProcessingMethod'),
        gpsAreaInformation: printable('GPS GPSAreaInformation'),
        // File / maker notes
        fileSource: ExifMetadata.fileSourceToString(fileSource),
        fileSourceCode: fileSource,
        imageType: printable('EXIF ImageType'),
        profileName: printable('EXIF ProfileName'),
        profileVersion: printable('EXIF ProfileVersion'),
        yCbCrPositioning: printable('EXIF YCbCrPositioning'),
        interopIndex: printable('EXIF InteroperabilityIndex'),
        interopVersion: printable('EXIF InteroperabilityVersion'),
        rawTags: tags.keys.toList()..sort(),
      );
    } catch (e, st) {
      debugPrint('ExifService: readFromBytes failed: $e\n$st');
      return const ExifMetadata();
    }
  }

  // === Histogram ===

  /// Computes R/G/B/W histograms in a single pass. Downscales large images
  /// by stride to keep this fast on big RAWs. Returns [HistogramData.empty]
  /// when the bytes can't be decoded.
  Future<HistogramData> computeHistogram(Uint8List bytes) async {
    try {
      final raw = await compute<Uint8List, Map<String, dynamic>>(
        _histogramPayload,
        bytes,
      );
      return HistogramData(
        red: List<int>.from(raw['red'] as List),
        green: List<int>.from(raw['green'] as List),
        blue: List<int>.from(raw['blue'] as List),
        white: List<int>.from(raw['white'] as List),
        maxValue: raw['maxValue'] as int,
        shadowsClip: (raw['shadowsClip'] as num).toDouble(),
        highlightsClip: (raw['highlightsClip'] as num).toDouble(),
      );
    } catch (e) {
      debugPrint('ExifService: histogram decode failed: $e');
      return HistogramData.empty;
    }
  }

  // === Dominant colors ===
  //
  // Simple median-cut style bucketization done on a downsampled image so it
  // runs in a few hundred ms on a phone. Returns at most [maxColors] entries
  // sorted by coverage.

  Future<List<DominantColor>> computeDominantColors(
    Uint8List bytes, {
    int maxColors = 5,
    int sampleStep = 8,
  }) async {
    try {
      final raw = await compute<List<Object>, List<List<num>>>(
        _dominantColorsPayload,
        <Object>[bytes, maxColors, sampleStep],
      );
      return raw
          .map(
            (value) => DominantColor(
              r: value[0].toInt(),
              g: value[1].toInt(),
              b: value[2].toInt(),
              percentage: value[3].toDouble(),
              distanceFromCenter: value[4].toInt(),
            ),
          )
          .toList(growable: false);
    } catch (e) {
      debugPrint('ExifService: dominant colors failed: $e');
      return const [];
    }
  }

  // === EXIF GPS helpers ===

  double? _dmsToDecimal(String? raw) {
    if (raw == null) return null;
    final parts = raw.split(',').map((s) => s.trim()).toList();
    if (parts.length != 3) return null;
    final d = _rationalToDouble(parts[0]);
    final m = _rationalToDouble(parts[1]);
    final s = _rationalToDouble(parts[2]);
    if (d == null || m == null || s == null) return null;
    return d + (m / 60.0) + (s / 3600.0);
  }

  double? _rationalToDouble(String s) {
    if (s.contains('/')) {
      final f = s.split('/');
      if (f.length != 2) return null;
      final num = double.tryParse(f[0].trim());
      final den = double.tryParse(f[1].trim());
      if (num == null || den == null || den == 0) return null;
      return num / den;
    }
    return double.tryParse(s);
  }
}

Map<String, dynamic> _histogramPayload(Uint8List bytes) {
  try {
    final decoded = img.decodeImage(bytes);
    if (decoded == null) return _emptyHistogramPayload();
    final pixels = decoded.width * decoded.height;
    final image = pixels > 16 * 1000 * 1000
        ? img.copyResize(
            decoded,
            width: decoded.width >= decoded.height ? 4096 : null,
            height: decoded.height > decoded.width ? 4096 : null,
          )
        : decoded;
    final histogram = _histogramFromImageData(image);
    return {
      'red': histogram.red,
      'green': histogram.green,
      'blue': histogram.blue,
      'white': histogram.white,
      'maxValue': histogram.maxValue,
      'shadowsClip': histogram.shadowsClip,
      'highlightsClip': histogram.highlightsClip,
    };
  } catch (_) {
    return _emptyHistogramPayload();
  }
}

Map<String, dynamic> _emptyHistogramPayload() => {
  'red': const <int>[],
  'green': const <int>[],
  'blue': const <int>[],
  'white': const <int>[],
  'maxValue': 0,
  'shadowsClip': 0.0,
  'highlightsClip': 0.0,
};

HistogramData _histogramFromImageData(img.Image image) {
  final red = List<int>.filled(256, 0);
  final green = List<int>.filled(256, 0);
  final blue = List<int>.filled(256, 0);
  final white = List<int>.filled(256, 0);
  final totalPixels = image.width * image.height;
  final step = totalPixels > 4096 * 4096
      ? 8
      : totalPixels > 2048 * 2048
      ? 4
      : totalPixels > 1024 * 1024
      ? 2
      : 1;

  var maxValue = 0;
  var sampled = 0;
  for (var y = 0; y < image.height; y += step) {
    for (var x = 0; x < image.width; x += step) {
      final pixel = image.getPixel(x, y);
      final r = pixel.r.toInt().clamp(0, 255).toInt();
      final g = pixel.g.toInt().clamp(0, 255).toInt();
      final b = pixel.b.toInt().clamp(0, 255).toInt();
      final w = ((r + g + b) / 3).round().clamp(0, 255).toInt();
      red[r]++;
      green[g]++;
      blue[b]++;
      white[w]++;
      sampled++;
      if (red[r] > maxValue) maxValue = red[r];
      if (green[g] > maxValue) maxValue = green[g];
      if (blue[b] > maxValue) maxValue = blue[b];
      if (white[w] > maxValue) maxValue = white[w];
    }
  }

  double ratio(int value) => sampled == 0 ? 0.0 : value / sampled;
  final shadowsClip = [
    ratio(red[0] + red[1]),
    ratio(green[0] + green[1]),
    ratio(blue[0] + blue[1]),
  ].reduce((a, b) => a > b ? a : b);
  final highlightsClip = [
    ratio(red[254] + red[255]),
    ratio(green[254] + green[255]),
    ratio(blue[254] + blue[255]),
  ].reduce((a, b) => a > b ? a : b);

  return HistogramData(
    red: red,
    green: green,
    blue: blue,
    white: white,
    maxValue: maxValue,
    shadowsClip: shadowsClip,
    highlightsClip: highlightsClip,
  );
}

List<List<num>> _dominantColorsPayload(List<Object> args) {
  try {
    final bytes = args[0] as Uint8List;
    final maxColors = (args[1] as int).clamp(1, 20).toInt();
    final sampleStep = (args[2] as int).clamp(1, 64).toInt();
    final decoded = img.decodeImage(bytes);
    if (decoded == null) return const [];
    final pixels = decoded.width * decoded.height;
    final image = pixels > 16 * 1000 * 1000
        ? img.copyResize(
            decoded,
            width: decoded.width >= decoded.height ? 4096 : null,
            height: decoded.height > decoded.width ? 4096 : null,
          )
        : decoded;
    return _dominantColorsFromImageData(image, maxColors, sampleStep)
        .map(
          (color) => <num>[
            color.r,
            color.g,
            color.b,
            color.percentage,
            color.distanceFromCenter,
          ],
        )
        .toList(growable: false);
  } catch (_) {
    return const [];
  }
}

List<DominantColor> _dominantColorsFromImageData(
  img.Image image,
  int maxColors,
  int sampleStep,
) {
  final buckets = <int, int>{};
  var total = 0;
  var index = 0;
  for (final pixel in image) {
    if (index % sampleStep == 0) {
      final r = pixel.r.toInt() & 0xF0;
      final g = pixel.g.toInt() & 0xF0;
      final b = pixel.b.toInt() & 0xF0;
      final key = (r << 16) | (g << 8) | b;
      buckets[key] = (buckets[key] ?? 0) + 1;
      total++;
    }
    index++;
  }
  if (total == 0) return const [];
  final entries = buckets.entries.toList()
    ..sort((a, b) => b.value.compareTo(a.value));
  return entries
      .take(maxColors)
      .map((entry) {
        final r = (entry.key >> 16) & 0xFF;
        final g = (entry.key >> 8) & 0xFF;
        final b = entry.key & 0xFF;
        final luminance = (0.299 * r + 0.587 * g + 0.114 * b).round();
        return DominantColor(
          r: r,
          g: g,
          b: b,
          percentage: entry.value / total,
          distanceFromCenter: (128 - luminance).abs(),
        );
      })
      .toList(growable: false);
}
