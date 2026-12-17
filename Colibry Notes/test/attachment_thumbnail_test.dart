import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenith_notes/ui/widgets/attachment_thumbnail.dart';

void main() {
  testWidgets('invalid image data shows a fallback and updates safely', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: AttachmentThumbnail(dataBase64: 'invalid!')),
    );
    expect(find.byIcon(Icons.broken_image_outlined), findsOneWidget);
    await tester.pumpWidget(
      const MaterialApp(home: AttachmentThumbnail(dataBase64: 'also invalid!')),
    );
    expect(find.byIcon(Icons.broken_image_outlined), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
