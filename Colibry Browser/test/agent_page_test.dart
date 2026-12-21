import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenith_browser/ui/screens/agent_page.dart';
import 'package:zenith_browser/ui/widgets/granite/granite_view.dart';

void main() {
  testWidgets('review locally, send once, follow up by id and close', (tester) async {
    const bridge = MethodChannel('colibry/browser/page');
    const tab = MethodChannel('test/active-tab');
    final controller = GraniteController();
    final calls = <MethodCall>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(tab, (call) async {
      if (call.method != 'readPage') return null;
      return {'url': 'https://example.org/', 'key': 'abc', 'text': 'Sample article'};
    });
    messenger.setMockMethodCallHandler(bridge, (call) async {
      calls.add(call);
      if (call.method != 'ask') return null;
      return jsonEncode({'id': 'temporary:1', 'date': 'Today', 'answer': 'Explanation'});
    });
    addTearDown(() {
      controller.dispose();
      messenger.setMockMethodCallHandler(tab, null);
      messenger.setMockMethodCallHandler(bridge, null);
    });
    controller.setChannel(tab);
    await tester.pumpWidget(MaterialApp(home: Builder(builder: (context) {
      return TextButton(
        onPressed: () => unawaited(askAgent(context, controller)),
        child: const Text('Show'),
      );
    })));
    await tester.tap(find.text('Show'));
    await tester.pumpAndSettle();
    final initial = tester.getTopLeft(find.text('Ask Agent')).dy;
    await tester.tap(find.text('Expand'));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('Ask Agent')).dy, lessThan(initial));
    await tester.tap(find.text('Show page'));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('Ask Agent')).dy, closeTo(initial, 1));
    await tester.tap(find.textContaining('Review 14'));
    await tester.pumpAndSettle();
    expect(find.text('Sample article'), findsOneWidget);
    expect(calls.map((call) => call.method), ['protect']);
    await tester.tap(find.byTooltip('Back to chat'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byType(SwitchListTile));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(SwitchListTile));
    await tester.pumpAndSettle();
    for (final question in ['Explain', 'Give an example']) {
      await tester.enterText(find.byType(TextField), question);
      await tester.tap(find.byIcon(Icons.send));
      await tester.pumpAndSettle();
    }
    final requests = calls.where((c) => c.method == 'ask').map((c) => c.arguments as Map).toList();
    expect(requests.first['text'], 'Sample article');
    expect(requests.first['temporary'], isTrue);
    expect(requests.last['id'], 'temporary:1');
    expect(requests.last.containsKey('text'), isFalse);
    expect(find.byTooltip('Browser chat history'), findsNothing);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(calls.last.method, 'close');
  });
}
