import 'package:colibry_center/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:zenith_ui/zenith_ui.dart';

void main() {
  const center = {
    'id': 'com.colibry.center',
    'installed': '1.0',
    'name': 'Center',
    'number': 20,
    'newer': true,
    'size': 1000000,
    'version': '2.0',
    'availableCode': 200,
    'code': 100,
  };
  const keyboard = {
    'id': 'com.colibry.keyboard',
    'installed': '1.0',
    'name': 'Keyboard',
    'number': 17,
    'newer': true,
    'size': 1000000,
    'version': '2.0',
    'availableCode': 200,
    'code': 100,
  };
  test(
    'batch skips fresh installs and current apps, leaving self-update last',
    () {
      final apps = [
        SuiteApp(center),
        SuiteApp({...keyboard, 'installed': null}),
        SuiteApp({...keyboard, 'newer': false}),
        SuiteApp(keyboard),
      ];
      expect(updateQueue(apps).map((a) => a.name), ['Keyboard', 'Center']);
      expect(apps[1].action, 'Download');
      expect(apps[2].action, 'Open');
      expect(SuiteApp({...center, 'newer': false}).action, 'About');
    },
  );

  testWidgets(
    'manual refresh and batch stop at first unconfirmed installation',
    (tester) async {
      final actions = <String>[];
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(bridge, (call) async {
        switch (call.method) {
          case 'updatesTab':
            return false;
          case 'snapshot':
            return {
              'apps': [center, keyboard],
              'daily': false,
              'revision': 1,
              'checked': 1000,
            };
          case 'refresh':
            actions.add('check');
            return null;
          case 'permission':
            return true;
          case 'download':
            actions.add('download ${call.arguments['id']}');
            return null;
          case 'install':
            actions.add('install ${call.arguments['id']}');
            return false;
          default:
            fail('Unexpected: ${call.method}');
        }
      });
      addTearDown(() => messenger.setMockMethodCallHandler(bridge, null));
      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => ThemeController(),
          child: const CenterApp(),
        ),
      );
      await tester.pump();
      expect(actions, isEmpty);
      await tester.tap(find.text('Check for updates'));
      await tester.pump();
      await tester.tap(find.text('Update all'));
      await tester.pump();
      await tester.pump();
      expect(actions, [
        'check',
        'download com.colibry.keyboard',
        'install com.colibry.keyboard',
      ]);
      expect(
        find.textContaining('Installation did not finish'),
        findsOneWidget,
      );
    },
  );
}
