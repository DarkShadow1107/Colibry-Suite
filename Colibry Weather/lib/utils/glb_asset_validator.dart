import 'dart:typed_data';

import 'package:flutter/services.dart';

/// Canonical paths for every GLB bundled with Weather.
///
/// Keeping these paths in one place makes it harder for a viewer to refer to a
/// file that is not part of the application bundle.
abstract final class GlbAssetPaths {
  static const sun = 'assets/sun.glb';
  static const moon = 'assets/moon_small.glb';
  static const mercury = 'assets/mercury.glb';
  static const venus = 'assets/venus.glb';
  static const earth = 'assets/Earth_1_12756.glb';
  static const mars = 'assets/mars.glb';
  static const jupiter = 'assets/realistic_jupiter.glb';
  static const saturn = 'assets/saturn_planet.glb';
  static const uranus = 'assets/uranus.glb';
  static const neptune = 'assets/Neptune_1_49528.glb';
  static const pluto = 'assets/Pluto_1_2374.glb';

  // Venus is the bundled atmospheric model used when a weather-specific GLB
  // is unavailable. It is intentionally a real asset, not a placeholder path.
  static const weatherFallback = venus;

  static const all = <String>[
    sun,
    moon,
    mercury,
    venus,
    earth,
    mars,
    jupiter,
    saturn,
    uranus,
    neptune,
    pluto,
  ];
}

class GlbAssetValidation {
  final String assetPath;
  final bool exists;
  final bool hasValidHeader;
  final String? error;
  final int? version;
  final int? declaredLength;
  final int? actualLength;

  const GlbAssetValidation({
    required this.assetPath,
    required this.exists,
    required this.hasValidHeader,
    this.error,
    this.version,
    this.declaredLength,
    this.actualLength,
  });

  bool get isValid => exists && hasValidHeader;
}

final _validationResults = Expando<Map<String, Future<GlbAssetValidation>>>();

/// AssetBundle loads the complete asset. Cache only successful validation
/// metadata, never the GLB bytes, to avoid rereading models on every resume.
Future<GlbAssetValidation> validateGlbAsset(String assetPath,
    {AssetBundle? bundle}) {
  final source = bundle ?? rootBundle;
  final cache = _validationResults[source] ??= {};
  final existing = cache[assetPath];
  if (existing != null) return existing;
  final future = _validateGlbAsset(assetPath, bundle: source);
  cache[assetPath] = future;
  if (cache.length > 64) cache.remove(cache.keys.first);
  future.then((result) {
    if (!result.isValid && identical(cache[assetPath], future))
      cache.remove(assetPath);
  });
  return future;
}

/// The model viewer still performs the full glTF
/// parse, but this catches missing assets and common corrupt-bundle failures
/// before a WebView is created.
Future<GlbAssetValidation> _validateGlbAsset(
  String assetPath, {
  AssetBundle? bundle,
}) async {
  final normalizedPath = assetPath.trim();
  if (!normalizedPath.toLowerCase().endsWith('.glb')) {
    return GlbAssetValidation(
      assetPath: normalizedPath,
      exists: true,
      hasValidHeader: false,
      error: 'The model is not a GLB asset.',
    );
  }

  final AssetBundle assetBundle = bundle ?? rootBundle;
  final ByteData data;
  try {
    data = await assetBundle.load(normalizedPath);
  } on Object catch (error) {
    return GlbAssetValidation(
      assetPath: normalizedPath,
      exists: false,
      hasValidHeader: false,
      error: 'The bundled model could not be found: $error',
    );
  }

  final bytes = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  if (bytes.length < 12) {
    return GlbAssetValidation(
      assetPath: normalizedPath,
      exists: true,
      hasValidHeader: false,
      actualLength: bytes.length,
      error: 'The GLB header is incomplete.',
    );
  }

  const magic = <int>[0x67, 0x6C, 0x54, 0x46];
  final hasMagic = bytes[0] == magic[0] &&
      bytes[1] == magic[1] &&
      bytes[2] == magic[2] &&
      bytes[3] == magic[3];
  final header = ByteData.view(bytes.buffer, bytes.offsetInBytes, bytes.length);
  final version = header.getUint32(4, Endian.little);
  final declaredLength = header.getUint32(8, Endian.little);

  if (!hasMagic) {
    return GlbAssetValidation(
      assetPath: normalizedPath,
      exists: true,
      hasValidHeader: false,
      version: version,
      declaredLength: declaredLength,
      actualLength: bytes.length,
      error: 'The GLB magic header is invalid.',
    );
  }
  if (version != 2) {
    return GlbAssetValidation(
      assetPath: normalizedPath,
      exists: true,
      hasValidHeader: false,
      version: version,
      declaredLength: declaredLength,
      actualLength: bytes.length,
      error: 'The GLB version is unsupported.',
    );
  }
  if (declaredLength < 12 || declaredLength > bytes.length) {
    return GlbAssetValidation(
      assetPath: normalizedPath,
      exists: true,
      hasValidHeader: false,
      version: version,
      declaredLength: declaredLength,
      actualLength: bytes.length,
      error: 'The GLB declares more data than the bundled file contains.',
    );
  }

  return GlbAssetValidation(
    assetPath: normalizedPath,
    exists: true,
    hasValidHeader: true,
    version: version,
    declaredLength: declaredLength,
    actualLength: bytes.length,
  );
}
