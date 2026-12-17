import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenith_weather/utils/glb_asset_validator.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('accepts a GLB v2 header with a complete declared length', () async {
    final bundle = _MemoryAssetBundle(<String, Uint8List>{
      'valid.glb': _glbBytes(),
    });

    final result = await validateGlbAsset('valid.glb', bundle: bundle);

    expect(result.isValid, isTrue);
    expect(result.version, 2);
    expect(result.declaredLength, 12);
    expect(result.actualLength, 12);
  });

  test('rejects missing, non-GLB, unsupported, and truncated assets', () async {
    final bundle = _MemoryAssetBundle(<String, Uint8List>{
      'bad-magic.glb': _glbBytes(magic: const [0, 0, 0, 0]),
      'bad-version.glb': _glbBytes(version: 1),
      'truncated.glb': Uint8List(8),
    });

    expect(
      (await validateGlbAsset('missing.glb', bundle: bundle)).isValid,
      isFalse,
    );
    expect(
      (await validateGlbAsset('not-a-model.txt', bundle: bundle)).isValid,
      isFalse,
    );
    expect(
      (await validateGlbAsset('bad-magic.glb', bundle: bundle)).isValid,
      isFalse,
    );
    expect(
      (await validateGlbAsset('bad-version.glb', bundle: bundle)).isValid,
      isFalse,
    );
    expect(
      (await validateGlbAsset('truncated.glb', bundle: bundle)).isValid,
      isFalse,
    );
  });

  test('all catalogued application assets exist and have GLB headers',
      () async {
    final results = await Future.wait(
      GlbAssetPaths.all.map((path) => validateGlbAsset(path)),
    );

    expect(results, hasLength(GlbAssetPaths.all.length));
    expect(results.every((result) => result.isValid), isTrue);
  });
}

Uint8List _glbBytes({
  List<int> magic = const [0x67, 0x6C, 0x54, 0x46],
  int version = 2,
  int declaredLength = 12,
}) {
  final bytes = Uint8List(12);
  bytes.setRange(0, 4, magic);
  final header = ByteData.sublistView(bytes)
    ..setUint32(4, version, Endian.little)
    ..setUint32(8, declaredLength, Endian.little);
  return header.buffer.asUint8List();
}

class _MemoryAssetBundle extends CachingAssetBundle {
  final Map<String, Uint8List> assets;

  _MemoryAssetBundle(this.assets);

  @override
  Future<ByteData> load(String key) async {
    final bytes = assets[key];
    if (bytes == null) throw FlutterError('Missing test asset: $key');
    return ByteData.sublistView(bytes);
  }
}
