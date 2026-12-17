// ignore_for_file: avoid_print

import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter_svg/flutter_svg.dart'; // ignore: depend_on_referenced_packages

Future<void> main() async {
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
    final pngFile = File('lib/icons/icon.png');
    await pngFile.writeAsBytes(byteData.buffer.asUint8List());
    print('PNG saved: ${pngFile.path} (${byteData.lengthInBytes} bytes)');
  }
}
