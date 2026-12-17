// ignore_for_file: avoid_print

import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_svg/flutter_svg.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Convert SVG to PNG', () async {
    final svgFile = File('lib/icons/icon.svg');
    final svgString = await svgFile.readAsString();
    print('SVG length: ${svgString.length}');

    final loader = SvgStringLoader(svgString);
    final pictureInfo = await vg.loadPicture(loader, null);
    final picture = pictureInfo.picture;

    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    canvas.drawPicture(picture);
    final recordedPicture = recorder.endRecording();

    final image = await recordedPicture.toImage(1024, 1024);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    if (byteData != null) {
      final pngFile = File(
        '${Directory.systemTemp.path}${Platform.pathSeparator}zenith_converter_icon_test.png',
      );
      await pngFile.writeAsBytes(byteData.buffer.asUint8List());
      addTearDown(() async {
        if (await pngFile.exists()) await pngFile.delete();
      });
      print('PNG saved to a temporary test file (${byteData.lengthInBytes} bytes)');
    }
  });
}
