class ExifMetadata {
  // === Device / camera identification ===
  final String make;
  final String model;
  final String modelAlias;
  final String bodySerialNumber;
  final String cameraOwnerName;
  final String software;
  final String firmwareVersion;
  final String artist;
  final String copyright;

  // === Lens ===
  final String lensMake;
  final String lensModel;
  final String lensSerialNumber;
  final String lensSpecification;

  // === Dates ===
  final String dateTime;
  final String dateTimeOriginal;
  final String dateTimeDigitized;
  final String subSecTime;
  final String subSecTimeOriginal;
  final String offsetTime;
  final String offsetTimeOriginal;

  // === Exposure ===
  final int? iso;
  final int? isoExpansion;
  final String shutterSpeed;
  final String aperture;
  final String exposureBias;
  final String exposureProgram;
  final int? exposureProgramCode;
  final String exposureMode;
  final int? exposureModeCode;
  final String meteringMode;
  final int? meteringModeCode;
  final String gainControl;
  final int? gainControlCode;
  final String contrast;
  final int? contrastCode;
  final String saturation;
  final int? saturationCode;
  final String sharpness;
  final int? sharpnessCode;
  final String digitalZoomRatio;

  // === Lens details ===
  final String focalLength;
  final int? focalLength35mm;
  final String subjectDistance;
  final String subjectDistanceRange;

  // === Flash ===
  final int? flash;
  final String flashDescription;
  final int? flashEnergy;
  final String flashEnergyText;
  final int? spatialFrequencyResponse;

  // === White balance / color ===
  final int? whiteBalance;
  final String whiteBalanceDescription;
  final int? lightSource;
  final String lightSourceDescription;
  final int? colorSpace;
  final String colorSpaceDescription;
  final int? photometricInterpretation;
  final int? bitsPerSample;
  final int? samplesPerPixel;
  final String customRendered;
  final int? customRenderedCode;

  // === Scene / focus ===
  final int? sceneCaptureType;
  final String sceneCaptureTypeDescription;
  final int? sceneType;
  final String sceneTypeDescription;
  final int? focusMode;
  final String focusModeDescription;
  final String afPoint;
  final int? afPointsUsed;
  final String subjectArea;
  final String subjectLocation;

  // === Image attributes ===
  final int? orientation;
  final String orientationDescription;
  final double? pixelWidth;
  final double? pixelHeight;
  final int? exifImageWidth;
  final int? exifImageHeight;
  final int? resolutionUnit;
  final String resolutionUnitDescription;
  final double? xResolution;
  final double? yResolution;

  // === GPS ===
  final double? gpsLatitude;
  final double? gpsLongitude;
  final double? gpsAltitude;
  final String gpsAltitudeRef;
  final String gpsImgDirection;
  final String gpsImgDirectionRef;
  final String gpsDestBearing;
  final String gpsDestBearingRef;
  final String gpsDateStamp;
  final String gpsTimeStamp;
  final String gpsProcessingMethod;
  final String gpsAreaInformation;

  // === File / maker notes ===
  final String fileSource;
  final int? fileSourceCode;
  final String imageType;
  final String profileName;
  final String profileVersion;
  final String yCbCrPositioning;
  final String interopIndex;
  final String interopVersion;

  // === Raw tag dump for the advanced panel ===
  final List<String> rawTags;

  const ExifMetadata({
    this.make = '',
    this.model = '',
    this.modelAlias = '',
    this.bodySerialNumber = '',
    this.cameraOwnerName = '',
    this.software = '',
    this.firmwareVersion = '',
    this.artist = '',
    this.copyright = '',
    this.lensMake = '',
    this.lensModel = '',
    this.lensSerialNumber = '',
    this.lensSpecification = '',
    this.dateTime = '',
    this.dateTimeOriginal = '',
    this.dateTimeDigitized = '',
    this.subSecTime = '',
    this.subSecTimeOriginal = '',
    this.offsetTime = '',
    this.offsetTimeOriginal = '',
    this.iso,
    this.isoExpansion,
    this.shutterSpeed = '',
    this.aperture = '',
    this.exposureBias = '',
    this.exposureProgram = '',
    this.exposureProgramCode,
    this.exposureMode = '',
    this.exposureModeCode,
    this.meteringMode = '',
    this.meteringModeCode,
    this.gainControl = '',
    this.gainControlCode,
    this.contrast = '',
    this.contrastCode,
    this.saturation = '',
    this.saturationCode,
    this.sharpness = '',
    this.sharpnessCode,
    this.digitalZoomRatio = '',
    this.focalLength = '',
    this.focalLength35mm,
    this.subjectDistance = '',
    this.subjectDistanceRange = '',
    this.flash,
    this.flashDescription = '',
    this.flashEnergy,
    this.flashEnergyText = '',
    this.spatialFrequencyResponse,
    this.whiteBalance,
    this.whiteBalanceDescription = '',
    this.lightSource,
    this.lightSourceDescription = '',
    this.colorSpace,
    this.colorSpaceDescription = '',
    this.photometricInterpretation,
    this.bitsPerSample,
    this.samplesPerPixel,
    this.customRendered = '',
    this.customRenderedCode,
    this.sceneCaptureType,
    this.sceneCaptureTypeDescription = '',
    this.sceneType,
    this.sceneTypeDescription = '',
    this.focusMode,
    this.focusModeDescription = '',
    this.afPoint = '',
    this.afPointsUsed,
    this.subjectArea = '',
    this.subjectLocation = '',
    this.orientation,
    this.orientationDescription = '',
    this.pixelWidth,
    this.pixelHeight,
    this.exifImageWidth,
    this.exifImageHeight,
    this.resolutionUnit,
    this.resolutionUnitDescription = '',
    this.xResolution,
    this.yResolution,
    this.gpsLatitude,
    this.gpsLongitude,
    this.gpsAltitude,
    this.gpsAltitudeRef = '',
    this.gpsImgDirection = '',
    this.gpsImgDirectionRef = '',
    this.gpsDestBearing = '',
    this.gpsDestBearingRef = '',
    this.gpsDateStamp = '',
    this.gpsTimeStamp = '',
    this.gpsProcessingMethod = '',
    this.gpsAreaInformation = '',
    this.fileSource = '',
    this.fileSourceCode,
    this.imageType = '',
    this.profileName = '',
    this.profileVersion = '',
    this.yCbCrPositioning = '',
    this.interopIndex = '',
    this.interopVersion = '',
    this.rawTags = const <String>[],
  });

  bool get isEmpty =>
      make.isEmpty &&
      model.isEmpty &&
      lensModel.isEmpty &&
      iso == null &&
      shutterSpeed.isEmpty &&
      aperture.isEmpty &&
      focalLength.isEmpty &&
      flashDescription.isEmpty &&
      (gpsLatitude == null || gpsLongitude == null);

  /// Pretty camera model — "Apple iPhone 15 Pro" etc.
  String get fullDeviceName {
    final parts = <String>[];
    if (make.isNotEmpty) parts.add(make);
    if (model.isNotEmpty) parts.add(model);
    return parts.join(' ').trim();
  }

  /// Pretty lens identifier
  String get fullLensName {
    final parts = <String>[];
    if (lensMake.isNotEmpty) parts.add(lensMake);
    if (lensModel.isNotEmpty) parts.add(lensModel);
    return parts.join(' ').trim();
  }

  bool get hasGps => gpsLatitude != null && gpsLongitude != null;
  bool get hasExposure =>
      iso != null || shutterSpeed.isNotEmpty || aperture.isNotEmpty;

  // === Description helpers ===

  static String orientationToString(int? v) {
    if (v == null) return '';
    switch (v) {
      case 1:
        return 'Normal';
      case 2:
        return 'Mirror horizontal';
      case 3:
        return 'Rotate 180°';
      case 4:
        return 'Mirror vertical';
      case 5:
        return 'Mirror horizontal & rotate 270° CW';
      case 6:
        return 'Rotate 90° CW';
      case 7:
        return 'Mirror horizontal & rotate 90° CW';
      case 8:
        return 'Rotate 270° CW';
      default:
        return 'Unknown ($v)';
    }
  }

  static String whiteBalanceToString(int? v) {
    if (v == null) return '';
    switch (v) {
      case 0:
        return 'Auto';
      case 1:
        return 'Manual';
      default:
        return 'Unknown ($v)';
    }
  }

  static String meteringModeToString(int? v) {
    if (v == null) return '';
    switch (v) {
      case 0:
        return 'Unknown';
      case 1:
        return 'Average';
      case 2:
        return 'Center-weighted average';
      case 3:
        return 'Spot';
      case 4:
        return 'Multi-spot';
      case 5:
        return 'Pattern';
      case 6:
        return 'Partial';
      case 255:
        return 'Other';
      default:
        return 'Mode $v';
    }
  }

  static String sceneCaptureToString(int? v) {
    if (v == null) return '';
    switch (v) {
      case 0:
        return 'Standard';
      case 1:
        return 'Landscape';
      case 2:
        return 'Portrait';
      case 3:
        return 'Night scene';
      default:
        return 'Scene $v';
    }
  }

  static String sceneTypeToString(int? v) {
    if (v == null) return '';
    switch (v) {
      case 1:
        return 'Directly photographed';
      case 2:
        return 'Scanned from film';
      case 3:
        return 'Scanned from print';
      default:
        return 'Type $v';
    }
  }

  static String lightSourceToString(int? v) {
    if (v == null) return '';
    switch (v) {
      case 0:
        return 'Unknown';
      case 1:
        return 'Daylight';
      case 2:
        return 'Fluorescent';
      case 3:
        return 'Tungsten';
      case 4:
        return 'Flash';
      case 9:
        return 'Fine weather';
      case 10:
        return 'Cloudy weather';
      case 11:
        return 'Shade';
      case 255:
        return 'Other';
      default:
        return 'Source $v';
    }
  }

  static String resolutionUnitToString(int? v) {
    if (v == null) return '';
    switch (v) {
      case 1:
        return 'None';
      case 2:
        return 'inch';
      case 3:
        return 'cm';
      default:
        return 'Unit $v';
    }
  }

  static String focusModeToString(int? focusMode, int? afInfo) {
    if (focusMode != null) {
      switch (focusMode) {
        case 0:
          return 'Auto';
        case 1:
          return 'Manual';
        case 2:
          return 'Single AF';
        case 3:
          return 'Continuous AF';
        case 4:
          return 'AF-S';
        case 5:
          return 'AF-C';
        default:
          return 'Mode $focusMode';
      }
    }
    if (afInfo != null) {
      switch (afInfo) {
        case 0:
          return 'Single AF';
        case 1:
          return 'Continuous AF';
        default:
          return 'AF $afInfo';
      }
    }
    return '';
  }

  static String exposureProgramToString(int? v) {
    if (v == null) return '';
    switch (v) {
      case 0:
        return 'Not defined';
      case 1:
        return 'Manual';
      case 2:
        return 'Program AE';
      case 3:
        return 'Aperture-priority AE';
      case 4:
        return 'Shutter speed priority AE';
      case 5:
        return 'Creative (Slow speed)';
      case 6:
        return 'Action (High speed)';
      case 7:
        return 'Portrait';
      case 8:
        return 'Landscape';
      default:
        return 'Program $v';
    }
  }

  static String exposureModeToString(int? v) {
    if (v == null) return '';
    switch (v) {
      case 0:
        return 'Auto';
      case 1:
        return 'Manual';
      case 2:
        return 'Auto bracket';
      default:
        return 'Mode $v';
    }
  }

  static String gainControlToString(int? v) {
    if (v == null) return '';
    switch (v) {
      case 0:
        return 'None';
      case 1:
        return 'Low gain up';
      case 2:
        return 'High gain up';
      case 3:
        return 'Low gain down';
      case 4:
        return 'High gain down';
      default:
        return 'Level $v';
    }
  }

  static String contrastToString(int? v) {
    if (v == null) return '';
    switch (v) {
      case 0:
        return 'Normal';
      case 1:
        return 'Soft';
      case 2:
        return 'Hard';
      default:
        return 'Level $v';
    }
  }

  static String saturationToString(int? v) {
    if (v == null) return '';
    switch (v) {
      case 0:
        return 'Normal';
      case 1:
        return 'Low';
      case 2:
        return 'High';
      default:
        return 'Level $v';
    }
  }

  static String sharpnessToString(int? v) {
    if (v == null) return '';
    switch (v) {
      case 0:
        return 'Normal';
      case 1:
        return 'Soft';
      case 2:
        return 'Hard';
      default:
        return 'Level $v';
    }
  }

  static String customRenderedToString(int? v) {
    if (v == null) return '';
    switch (v) {
      case 0:
        return 'Normal';
      case 1:
        return 'Custom';
      default:
        return 'Mode $v';
    }
  }

  static String fileSourceToString(int? v) {
    if (v == null) return '';
    switch (v) {
      case 1:
        return 'Film scanner';
      case 2:
        return 'Reflection print scanner';
      case 3:
        return 'Digital camera';
      default:
        return 'Source $v';
    }
  }

  static String colorSpaceToString(int? v) {
    if (v == null) return '';
    switch (v) {
      case 1:
        return 'sRGB';
      case 2:
        return 'Adobe RGB';
      case 3:
        return 'Wide Gamut RGB';
      case 4:
        return 'ICC Profile';
      case 5:
        return 'BT.2020';
      case 6:
        return 'Display P3';
      case 65535:
        return 'Uncalibrated';
      default:
        return '0x${v.toRadixString(16)}';
    }
  }

  static String flashToString(int? v) {
    if (v == null) return '';
    final fired = (v & 0x01) != 0;
    final mode = v & 0x1E;
    final ret = v & 0x06;
    final result = (v >> 6) & 0x03;

    final parts = <String>[];

    String modeStr;
    switch (mode) {
      case 0x00:
        modeStr = 'Off';
        break;
      case 0x02:
        modeStr = 'On';
        break;
      case 0x04:
        modeStr = 'Auto';
        break;
      case 0x06:
        modeStr = 'Red-eye reduction';
        break;
      case 0x10:
        modeStr = 'External';
        break;
      case 0x1E:
        modeStr = 'Off (compulsory)';
        break;
      default:
        modeStr = 'Mode 0x${mode.toRadixString(16)}';
        break;
    }
    parts.add(modeStr);

    if (fired) {
      if (ret == 0x04) {
        parts.add('(no return)');
      } else if (ret == 0x02) {
        parts.add('(return detected)');
      } else {
        parts.add('(fired)');
      }
    } else {
      parts.add('(did not fire)');
    }

    if (result == 2) {
      parts.add('— no return');
    } else if (result == 3) {
      parts.add('— return detected');
    }

    return parts.join(' ');
  }
}

class HistogramData {
  final List<int> red;
  final List<int> green;
  final List<int> blue;
  final List<int> white;
  final int maxValue;
  final double shadowsClip;
  final double highlightsClip;

  const HistogramData({
    required this.red,
    required this.green,
    required this.blue,
    required this.white,
    required this.maxValue,
    this.shadowsClip = 0,
    this.highlightsClip = 0,
  });

  static const empty = HistogramData(
    red: <int>[],
    green: <int>[],
    blue: <int>[],
    white: <int>[],
    maxValue: 0,
  );

  bool get isEmpty =>
      red.isEmpty && green.isEmpty && blue.isEmpty && white.isEmpty;

  /// Average per-channel value (0..255)
  double get averageLuminance {
    if (white.isEmpty) return 0;
    double sum = 0;
    int total = 0;
    for (int i = 0; i < white.length; i++) {
      sum += i * white[i];
      total += white[i];
    }
    return total == 0 ? 0 : sum / total;
  }
}

/// Sampled dominant color of an image with the percentage of the frame
/// that color covers.
class DominantColor {
  final int r;
  final int g;
  final int b;
  final double percentage;
  final int distanceFromCenter;

  const DominantColor({
    required this.r,
    required this.g,
    required this.b,
    required this.percentage,
    this.distanceFromCenter = 0,
  });

  int get luminance => (0.299 * r + 0.587 * g + 0.114 * b).round();

  /// "#A1B2C3"
  String get hex =>
      '#${r.toRadixString(16).padLeft(2, '0').toUpperCase()}'
      '${g.toRadixString(16).padLeft(2, '0').toUpperCase()}'
      '${b.toRadixString(16).padLeft(2, '0').toUpperCase()}';

  bool get isLight => luminance > 128;
}
