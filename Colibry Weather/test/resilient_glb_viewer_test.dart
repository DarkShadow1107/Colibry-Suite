import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenith_weather/ui/widgets/resilient_glb_viewer.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('offscreen models do not validate until scrolled into view',
      (tester) async {
    final bundle = _MemoryAssetBundle({});
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: SingleChildScrollView(
      controller: scroll,
      child: Column(children: [
        const SizedBox(height: 1200),
        SizedBox(
            height: 180,
            width: 220,
            child: ResilientGlbViewer(
                assetPath: 'hidden.glb',
                alt: 'Hidden model',
                assetBundle: bundle,
                fallback: const ColoredBox(color: Colors.blue))),
      ]),
    ))));
    await tester.pumpAndSettle();
    expect(bundle.loadCount, 0);
    scroll.jumpTo(scroll.position.maxScrollExtent);
    await tester.pump();
    expect(bundle.loadCount, 0);
    scroll.jumpTo(0);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 130));
    expect(bundle.loadCount, 0,
        reason: 'A brief pass should not load the model');
    scroll.jumpTo(scroll.position.maxScrollExtent);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 130));
    await tester.pumpAndSettle();
    expect(bundle.loadCount, 1);
    expect(find.text('3D unavailable'), findsOneWidget);
    scroll.jumpTo(0);
    await tester.pumpAndSettle();
    expect(bundle.loadCount, 1);
  });

  testWidgets('shows a retryable fallback for an invalid model',
      (tester) async {
    final bundle = _MemoryAssetBundle(<String, Uint8List>{});

    await tester.pumpWidget(
      MaterialApp(
        home: SizedBox(
          width: 220,
          height: 180,
          child: ResilientGlbViewer(
            assetPath: 'missing.glb',
            alt: 'Missing model',
            assetBundle: bundle,
            fallback: const ColoredBox(color: Colors.blue),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 130));
    await tester.pumpAndSettle();

    expect(find.text('3D unavailable'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);

    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(bundle.loadCount, greaterThanOrEqualTo(2));
  });

  testWidgets('does not create or validate a viewer when 3D is disabled',
      (tester) async {
    final bundle = _MemoryAssetBundle(<String, Uint8List>{});

    await tester.pumpWidget(
      MaterialApp(
        home: SizedBox(
          width: 100,
          height: 100,
          child: ResilientGlbViewer(
            assetPath: 'missing.glb',
            alt: 'Disabled model',
            enabled: false,
            assetBundle: bundle,
            fallback: const Text('CustomPaint fallback'),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('CustomPaint fallback'), findsOneWidget);
    expect(bundle.loadCount, 0);
  });

  testWidgets('resume checks current visibility before restarting 3D',
      (tester) async {
    final bundle = _MemoryAssetBundle({});
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    addTearDown(() => tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        ));
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          controller: scroll,
          child: Column(children: [
            const SizedBox(height: 1200),
            SizedBox(
              height: 180,
              width: 220,
              child: ResilientGlbViewer(
                assetPath: 'resume-test.glb',
                alt: 'Model',
                assetBundle: bundle,
                fallback: const ColoredBox(color: Colors.blue),
              ),
            ),
          ]),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    scroll.jumpTo(scroll.position.maxScrollExtent);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 130));
    await tester.pumpAndSettle();
    expect(bundle.loadCount, 1);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    scroll.jumpTo(0);
    // Resume before the pending scroll-visibility callback can run.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(bundle.loadCount, 1);
  });

  testWidgets('a model fully clipped inside the screen does not load',
      (tester) async {
    final bundle = _MemoryAssetBundle({});
    await tester.pumpWidget(MaterialApp(
      home: Center(
        child: ClipRect(
          child: SizedBox(
            width: 100,
            height: 100,
            child: Transform.translate(
              offset: const Offset(120, 0),
              child: ResilientGlbViewer(
                assetPath: 'clipped-test.glb',
                alt: 'Model',
                assetBundle: bundle,
                fallback: const ColoredBox(color: Colors.blue),
              ),
            ),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(bundle.loadCount, 0);
  });

  testWidgets('an offstage model stops pending validation without a ticker',
      (tester) async {
    final bundle = _DelayedAssetBundle();
    late StateSetter changeState;
    var offstage = false;
    await tester.pumpWidget(MaterialApp(
      home: StatefulBuilder(builder: (context, setState) {
        changeState = setState;
        return Offstage(
          offstage: offstage,
          child: SizedBox(
            width: 220,
            height: 180,
            child: ResilientGlbViewer(
              assetPath: 'offstage-test.glb',
              alt: 'Model',
              assetBundle: bundle,
              fallback: const ColoredBox(color: Colors.blue),
            ),
          ),
        );
      }),
    ));
    await tester.pump(const Duration(milliseconds: 130));
    expect(bundle.loadCount, 1);
    changeState(() => offstage = true);
    await tester.pump();
    await tester.pump();
    bundle.result.completeError(FlutterError('missing test asset'));
    await tester.pumpAndSettle();
    expect(find.text('3D unavailable', skipOffstage: false), findsNothing);
    expect(GlbViewerCoordinator.instance.isAvailable, isTrue);

    changeState(() => offstage = false);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 130));
    await tester.pumpAndSettle();
    expect(bundle.loadCount, 2);
    expect(find.text('3D unavailable'), findsOneWidget);
  });

  test('allows only one coordinated viewer lease', () {
    final coordinator = GlbViewerCoordinator.instance;
    final first = Object();
    final second = Object();

    expect(coordinator.tryAcquire(first), isTrue);
    expect(coordinator.tryAcquire(second), isFalse);
    coordinator.release(first);
    expect(coordinator.tryAcquire(second), isTrue);
    coordinator.release(second);
    expect(coordinator.isAvailable, isTrue);
  });
}

class _MemoryAssetBundle extends CachingAssetBundle {
  final Map<String, Uint8List> assets;
  int loadCount = 0;

  _MemoryAssetBundle(this.assets);

  @override
  Future<ByteData> load(String key) async {
    loadCount++;
    final bytes = assets[key];
    if (bytes == null) throw FlutterError('Missing test asset: $key');
    return ByteData.sublistView(bytes);
  }
}

class _DelayedAssetBundle extends CachingAssetBundle {
  final Completer<ByteData> result = Completer<ByteData>();
  int loadCount = 0;

  @override
  Future<ByteData> load(String key) {
    loadCount++;
    return result.future;
  }
}
