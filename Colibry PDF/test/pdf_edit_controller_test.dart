import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'dart:async';
import 'package:zenith_pdf/ui/widgets/pdf/pdf_view.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'dirty revision advances only for successful edits and save clears it',
    () async {
      const channel = MethodChannel('zenith/pdf/view/71');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final commands = <String>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        commands.add(call.method);
        if (call.method == 'deletePage')
          throw PlatformException(code: 'EDIT_FAILED');
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      final controller = PdfController()..bindView(71);
      addTearDown(controller.dispose);
      await controller.rotatePage();
      expect(controller.isDirty, isTrue);
      expect(controller.revision.value, 1);
      await expectLater(
        controller.deletePage(),
        throwsA(isA<PlatformException>()),
      );
      expect(controller.revision.value, 1);
      await controller.saveAs('content://document/output');
      expect(controller.isDirty, isFalse);
      expect(commands, ['rotatePage', 'deletePage', 'saveAs']);
    },
  );

  test('cancelled reader operations do not report a successful edit', () async {
    final controller = PdfController();
    addTearDown(controller.dispose);
    final pending = controller.rotatePage();
    controller.prepareForView(force: true);
    await expectLater(pending, throwsStateError);
    expect(controller.isDirty, isFalse);
    expect(controller.revision.value, 0);
  });

  test('closing during a save does not report success', () async {
    const channel = MethodChannel('zenith/pdf/view/72');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final save = Completer<void>();
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'saveAs') await save.future;
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final controller = PdfController()..bindView(72);
    addTearDown(controller.dispose);
    await controller.rotatePage();
    final pending = controller.saveAs('content://document/output');
    await Future<void>.delayed(Duration.zero);
    await controller.close();
    save.complete();
    await expectLater(pending, throwsStateError);
    expect(controller.isDirty, isTrue);
  });
}
