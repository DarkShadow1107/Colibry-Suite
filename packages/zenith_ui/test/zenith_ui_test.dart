import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zenith_ui/zenith_ui.dart';

void main() {
  test('ThemeController clamps corrupt persisted indexes', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'zenith_theme_index': 999,
    });
    final controller = ThemeController();

    await controller.init();

    expect(controller.themeIndex, GlassColors.themeNames.length - 1);
    await controller.setThemeIndex(-10);
    expect(controller.themeIndex, 0);

    await controller.setThemeIndex(999);
    expect(controller.themeIndex, GlassColors.themeNames.length - 1);
  });

  test(
    'ThemeController resets preferences with invalid stored types',
    () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'zenith_theme_index': 'not-an-int',
        'zenith_reduce_motion': 'not-a-bool',
      });
      final controller = ThemeController();

      await controller.init();

      expect(controller.themeIndex, 0);
      expect(controller.reduceMotion, isFalse);
      expect(controller.userAccent, isNull);
    },
  );

  test('ThemeController restores motion and accent preferences', () async {
    const accent = Color(0xFF123456);
    SharedPreferences.setMockInitialValues(<String, Object>{
      'zenith_theme_index': 2,
      'zenith_reduce_motion': true,
      'zenith_user_accent': accent.toARGB32(),
    });
    final controller = ThemeController();

    await controller.init();

    expect(controller.themeIndex, 2);
    expect(controller.reduceMotion, isTrue);
    expect(controller.userAccent, accent);
    expect(controller.theme.secondary, accent);

    await controller.setReduceMotion(false);
    await controller.setUserAccent(null);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('zenith_reduce_motion'), isFalse);
    expect(prefs.getInt('zenith_user_accent'), isNull);
  });

  test(
    'ThemeController remains usable when preferences are unavailable',
    () async {
      final controller = ThemeController(
        preferencesLoader: () async =>
            throw StateError('preferences unavailable'),
      );

      await controller.init();
      await controller.setThemeIndex(4);
      await controller.setReduceMotion(true);

      expect(controller.themeIndex, 4);
      expect(controller.reduceMotion, isTrue);
    },
  );

  test('zenithThemeData exposes theme-aware Material tokens', () {
    final materialTheme = zenithThemeData(themeIndex: 999);
    final extension = materialTheme.extension<ZenithThemeExtension>();

    expect(extension, isNotNull);
    expect(extension!.palette, GlassColors.themes['Nothing Phone']);
    expect(materialTheme.colorScheme.surface, extension.colors.surface);
    expect(extension.colors.error, GlassColors.accentPink);
  });

  testWidgets('glass uses an opaque, blur-free surface in high contrast', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(highContrast: true),
          child: Scaffold(body: GlassContainer(child: Text('Readable'))),
        ),
      ),
    );
    expect(find.text('Readable'), findsOneWidget);
    expect(find.byType(BackdropFilter), findsNothing);
  });

  testWidgets('glass keeps a bounded backdrop blur in normal contrast', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: GlassContainer(child: Text('Glass'))),
      ),
    );
    expect(find.byType(BackdropFilter), findsOneWidget);
  });

  testWidgets('disabled primary action is visually distinct and cannot fire', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              ZenithPrimaryButton(label: 'Ready', onPressed: () => taps++),
              const ZenithPrimaryButton(label: 'Unavailable'),
            ],
          ),
        ),
      ),
    );
    Color background(String label) {
      final ink = find.ancestor(
        of: find.text(label),
        matching: find.byType(InkWell),
      );
      final containers = find.ancestor(
        of: ink,
        matching: find.byType(Container),
      );
      return tester
                  .widgetList<Container>(containers)
                  .firstWhere(
                    (c) =>
                        c.decoration is BoxDecoration &&
                        (c.decoration as BoxDecoration).color != null,
                  )
                  .decoration
              is BoxDecoration
          ? (tester
                        .widgetList<Container>(containers)
                        .firstWhere(
                          (c) =>
                              c.decoration is BoxDecoration &&
                              (c.decoration as BoxDecoration).color != null,
                        )
                        .decoration!
                    as BoxDecoration)
                .color!
          : Colors.transparent;
    }

    expect(background('Ready'), isNot(background('Unavailable')));
    await tester.tap(find.text('Unavailable'));
    expect(taps, 0);
    await tester.tap(find.text('Ready'));
    expect(taps, 1);
  });

  testWidgets('glass maxWidth limits width without forcing expansion', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: UnconstrainedBox(
            child: GlassContainer(
              maxWidth: 300,
              padding: EdgeInsets.zero,
              borderWidth: 0,
              child: SizedBox(width: 60, height: 30),
            ),
          ),
        ),
      ),
    );
    expect(tester.getSize(find.byType(GlassContainer)).width, 60);
  });

  test('included support profiles are complete and app-specific', () {
    final profiles = ZenithSupportProfiles.all;
    expect(profiles, hasLength(14));
    expect(profiles.map((profile) => profile.id).toSet(), hasLength(14));

    const sectionTitles = <String>[
      'Getting Started',
      'Features & Tips',
      'Troubleshooting',
      'Contact Us',
    ];
    for (final profile in profiles) {
      expect(profile.displayName, isNotEmpty);
      expect(profile.theme.name, isNotEmpty);
      expect(profile.theme.accent, isNot(const Color(0x00000000)));
      expect(profile.capabilities, isNotEmpty);
      expect(profile.networkServices, isNotEmpty);
      expect(profile.privacy.overview, isNotEmpty);
      expect(profile.privacy.localData, isNotEmpty);
      expect(profile.privacy.permissions, isNotEmpty);
      expect(profile.terms.overview, isNotEmpty);
      expect(profile.terms.sections, isNotEmpty);
      expect(profile.legalRevision.revision, isNotEmpty);
      expect(profile.legalRevision.effectiveDate, isNotEmpty);
      expect(
        profile.sections.map((section) => section.title).toList(),
        sectionTitles,
      );
      expect(
        profile.sections.every((section) => section.items.isNotEmpty),
        isTrue,
      );
      expect(
        profile.mailTemplate(ZenithSupportMailTopic.feedback).subject,
        startsWith('[${profile.displayName}]'),
      );
      expect(
        profile
            .mailUri(
              topic: ZenithSupportMailTopic.bug,
              message: 'A reproducible example',
            )
            .queryParameters['body'],
        contains(profile.displayName),
      );
    }
  });

  testWidgets('ZenithFooter renders app metadata', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: ZenithFooter(appName: 'Zenith Test', version: '0.95 Beta'),
        ),
      ),
    );

    expect(find.text('Zenith Test  ·  v0.95 Beta'), findsOneWidget);
  });

  testWidgets('support renderer shows the four profile sections', (
    tester,
  ) async {
    const profile = ZenithSupportProfiles.calendar;
    await tester.pumpWidget(
      const MaterialApp(home: ZenithHelpFeedbackScreen(profile: profile)),
    );

    expect(find.text(profile.displayName), findsWidgets);
    expect(find.text('WHAT THIS APP DOES'), findsOneWidget);
    expect(find.text('Getting Started'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Features & Tips'),
      400,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Features & Tips'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Troubleshooting'),
      400,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Troubleshooting'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Contact Us'),
      400,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Contact Us'), findsOneWidget);
    expect(find.text('Privacy Policy'), findsNothing);
    expect(find.text('Terms of Use'), findsNothing);
  });

  testWidgets('legal renderer uses the profile revision and copy', (
    tester,
  ) async {
    const profile = ZenithSupportProfiles.vault;
    await tester.pumpWidget(
      const MaterialApp(
        home: ZenithLegalDocumentScreen(
          profile: profile,
          document: ZenithLegalDocument.privacy,
        ),
      ),
    );

    expect(find.text(profile.displayName), findsOneWidget);
    expect(find.textContaining(profile.legalRevision.revision), findsOneWidget);
    expect(find.text(profile.privacy.overview), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Network and services'),
      400,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Network and services'), findsOneWidget);
  });

  testWidgets('theme-aware widgets keep accessible tap targets', (
    tester,
  ) async {
    final controller = ThemeController();
    await controller.setThemeIndex(1);

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: controller,
        child: MaterialApp(
          theme: zenithThemeData(themeIndex: 1),
          home: Scaffold(
            body: Center(
              child: ZenithTextButton(
                key: const ValueKey('shared-button'),
                icon: Icons.info_outline,
                label: 'Details',
                onPressed: () {},
              ),
            ),
          ),
        ),
      ),
    );

    final renderBox = tester.renderObject<RenderBox>(
      find.byKey(const ValueKey('shared-button')),
    );
    expect(renderBox.size.height, greaterThanOrEqualTo(48));
    expect(renderBox.size.width, greaterThanOrEqualTo(48));
    expect(
      tester.getSemantics(find.byKey(const ValueKey('shared-button'))),
      matchesSemantics(
        isButton: true,
        isEnabled: true,
        hasEnabledState: true,
        label: 'Details',
      ),
    );
  });

  testWidgets('motionAware disables tickers for reduced motion', (
    tester,
  ) async {
    final controller = ThemeController();
    await controller.setReduceMotion(true);

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: controller,
        child: MaterialApp(
          home: Builder(
            builder: (context) => const SizedBox().motionAware(context),
          ),
        ),
      ),
    );

    final tickerModes = tester.widgetList<TickerMode>(find.byType(TickerMode));
    expect(tickerModes.any((mode) => !mode.enabled), isTrue);
  });
}
