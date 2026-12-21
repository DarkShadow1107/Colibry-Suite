import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:zenith_ui/zenith_ui.dart';

const bridge = MethodChannel('colibry/center');
typedef RowData = Map<Object?, Object?>;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final themes = ThemeController();
  await themes.init();
  runApp(ChangeNotifierProvider.value(value: themes, child: const CenterApp()));
}

class CenterApp extends StatelessWidget {
  const CenterApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Colibry Center',
    debugShowCheckedModeBanner: false,
    theme: ZenithTheme.fromController(context.watch<ThemeController>()),
    home: const Library(),
  );
}

class SuiteApp {
  SuiteApp(this.data);
  final RowData data;
  String get name => data['name'] as String;
  String get id => data['id'] as String;
  bool get self => id == 'com.colibry.center';
  bool get installed => data['installed'] != null;
  bool get available => data['newer'] == true;
  bool get update => installed && available;
  bool get ready => data['ready'] == true;
  int get code => data['availableCode'] as int;
  int get size => data['size'] as int;
  String get mb => '${(size / 1048576).toStringAsFixed(1)} MB';
  String get action {
    if (available) {
      return ready
          ? 'Install'
          : update
          ? 'Update'
          : 'Download';
    }
    if (installed && !self) return 'Open';
    return self ? 'About' : 'Details';
  }

  String get subtitle {
    if (data['blocked'] != null) return '${data['blocked']}';
    if (update) return '${data['installed']} → ${data['version']} · $mb';
    if (installed) return 'Installed · ${data['installed']}';
    if (available) return '${data['version']} · $mb';
    return 'No published beta yet';
  }

  Widget icon(double size) => Image.asset(
    'assets/icons/${data['number']}.png',
    width: size,
    height: size,
    excludeFromSemantics: true,
  );
}

List<SuiteApp> updateQueue(Iterable<SuiteApp> all) => [
  ...all.where((a) => a.update && !a.self),
  ...all.where((a) => a.update && a.self),
];

class Library extends StatefulWidget {
  const Library({super.key});
  @override
  State<Library> createState() => _LibraryState();
}

class _LibraryState extends State<Library> with WidgetsBindingObserver {
  RowData state = {};
  List<SuiteApp> apps = [];
  int tab = 0;
  final search = TextEditingController();
  String? failure;
  bool checking = false;
  bool canceling = false;
  SuiteApp? active;
  int received = 0;
  String phase = '';
  String queue = '';
  bool get busy => checking || active != null;
  bool get daily => state['daily'] == true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    bridge.setMethodCallHandler((call) async {
      if (!mounted) return;
      if (call.method == 'progress' &&
          active != null &&
          !canceling &&
          phase == 'Downloading' &&
          call.arguments is int) {
        final bytes = (call.arguments as int).clamp(0, active!.size);
        if (bytes > received) setState(() => received = bytes);
      }
      if (call.method == 'updates') showUpdates();
    });
    guard(start);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    bridge.setMethodCallHandler(null);
    search.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState lifecycle) {
    if (lifecycle == AppLifecycleState.resumed && !busy) guard(reload);
  }

  void showUpdates() => setState(() {
    search.clear();
    tab = 1;
  });

  Future<void> guard(Future<void> Function() task) async {
    try {
      await task();
    } on PlatformException catch (e) {
      if (mounted) setState(() => failure = e.message ?? 'Try again.');
    }
  }

  Future<void> start() async {
    await reload();
    if (!mounted) return;
    if (await bridge.invokeMethod<bool>('updatesTab') == true && mounted) {
      showUpdates();
    }
    if (mounted && daily) {
      await bridge.invokeMethod<void>('notifications');
      if (state['checked'] == 0) await refresh();
    }
  }

  Future<void> reload() async {
    final snapshot = (await bridge.invokeMapMethod<Object?, Object?>(
      'snapshot',
    ))!;
    if (!mounted) return;
    setState(() {
      state = snapshot;
      apps =
          (snapshot['apps'] as List).cast<RowData>().map(SuiteApp.new).toList()
            ..sort((a, b) {
              int rank(SuiteApp app) => app.update
                  ? 0
                  : app.installed
                  ? 1
                  : 2;
              final order = rank(a).compareTo(rank(b));
              return order == 0 ? a.name.compareTo(b.name) : order;
            });
    });
  }

  Future<void> refresh() async {
    if (busy || !mounted) return;
    setState(() {
      checking = true;
      failure = null;
    });
    try {
      await guard(() => bridge.invokeMethod<void>('refresh'));
      if (mounted) await guard(reload);
    } finally {
      if (mounted) setState(() => checking = false);
    }
  }

  Future<void> command(String method, [Map<String, Object?>? args]) =>
      guard(() => bridge.invokeMethod<void>(method, args));

  Future<void> change(String method, [bool? value]) async {
    if (method == 'clear' && busy) return;
    await command(method, {'value': value});
    if (method == 'daily' && value == true) await command('notifications');
    await guard(reload);
  }

  Future<void> process(List<SuiteApp> items, {bool install = true}) async {
    if (!mounted || busy || items.isEmpty) return;
    setState(() {
      failure = null;
      canceling = false;
    });
    bool synced = false;
    try {
      for (final (index, app) in items.indexed) {
        if (!mounted || canceling) return;
        synced = false;
        setState(() {
          queue = items.length > 1 ? '${index + 1}/${items.length} · ' : '';
          active = app;
          received = 0;
          phase = 'Downloading';
        });
        final args = {'id': app.id, 'code': app.code};
        if (!app.ready) await bridge.invokeMethod<void>('download', args);
        if (!mounted || !install || canceling) break;
        setState(() => phase = 'Waiting for Android');
        if (await bridge.invokeMethod<bool>('permission') != true) {
          throw PlatformException(
            code: 'permission',
            message: 'Allow installs from Center, then tap Install.',
          );
        }
        if (!mounted) return;
        await bridge.invokeMethod<bool>('install', args);
        if (!mounted) return;
        await reload();
        if (!mounted) return;
        synced = true;
        final current = apps.where((a) => a.id == app.id).firstOrNull;
        if ((current?.data['code'] as int? ?? 0) < app.code) {
          throw PlatformException(
            code: 'install',
            message: 'Installation did not finish. Tap Install to retry.',
          );
        }
      }
    } on PlatformException catch (e) {
      if (mounted && !canceling) {
        setState(() => failure = '${active?.name}: ${e.message}');
      }
    } finally {
      if (mounted && !synced) await guard(reload);
      if (mounted) setState(() => active = null);
    }
  }

  void act(SuiteApp app) {
    if (app.available) {
      process([app], install: app.ready || app.installed);
    } else if (app.installed && !app.self) {
      command('open', {'id': app.id});
    } else {
      details(app);
    }
  }

  void details(SuiteApp app) {
    final data = app.data;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: context.read<ThemeController>().theme.backgroundCard,
      showDragHandle: true,
      builder: (sheet) {
        void close() => Navigator.of(sheet).pop();
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                app.icon(72),
                Text(app.name, style: Theme.of(sheet).textTheme.headlineMedium),
                Text('${data['description']}'),
                const SizedBox(height: 16),
                if (app.installed)
                  Text('Installed: ${data['installed']} (${data['code']})'),
                if (data['tag'] != null) ...[
                  Text('Beta: ${data['version']} (${app.code}) · ${app.mb}'),
                  Text('ARM64 · Android API ${data['min']}+'),
                  const Divider(height: 32),
                  Text(
                    'Release notes',
                    style: Theme.of(sheet).textTheme.titleMedium,
                  ),
                  SelectableText('${data['notes']}'),
                ],
                if (data['blocked'] != null) Text('\n${data['blocked']}'),
                if (app.available)
                  const Text(
                    '\nAndroid will ask you to allow installs from Center and confirm the installation.',
                  ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (app.available)
                      FilledButton(
                        onPressed: busy
                            ? null
                            : () {
                                close();
                                act(app);
                              },
                        child: Text(app.action),
                      ),
                    if (app.installed && !app.self)
                      OutlinedButton(
                        onPressed: () {
                          close();
                          command('open', {'id': app.id});
                        },
                        child: const Text('Open'),
                      ),
                    if (app.installed && app.id == 'com.colibry.keyboard')
                      OutlinedButton(
                        onPressed: () => command('keyboard'),
                        child: const Text('Set up keyboard'),
                      ),
                    TextButton.icon(
                      onPressed: () => command('github', {'tag': data['tag']}),
                      icon: const Icon(Icons.open_in_new),
                      label: const Text('GitHub release'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget tile(SuiteApp app) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: GlassContainer(
      padding: const EdgeInsets.all(12),
      blur: 0,
      elevated: false,
      borderRadius: 22,
      child: LayoutBuilder(
        builder: (context, box) {
          final narrow =
              box.maxWidth < 315 ||
              MediaQuery.textScalerOf(context).scale(14) > 18;
          final button = FilledButton.tonal(
            onPressed: busy && app.available ? null : () => act(app),
            child: Text(app.action),
          );
          final info = InkWell(
            onTap: () => details(app),
            child: Row(
              children: [
                app.icon(48),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        app.name,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Text(
                        app.subtitle,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
          return narrow
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [info, const SizedBox(height: 8), button],
                )
              : Row(
                  children: [
                    Expanded(child: info),
                    const SizedBox(width: 6),
                    button,
                  ],
                );
        },
      ),
    ),
  );

  Widget settings() => GlassContainer(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Column(
      children: [
        SwitchListTile(
          title: const Text('Check every 24 hours'),
          subtitle: const Text('Notify me without downloading'),
          value: daily,
          onChanged: (v) => change('daily', v),
        ),
        SwitchListTile(
          title: const Text('Wi-Fi only downloads'),
          value: state['wifi'] == true,
          onChanged: (v) => change('wifi', v),
        ),
        ListTile(
          title: const Text('Update notifications'),
          leading: const Icon(Icons.notifications_outlined),
          onTap: () => command('notifications', {'value': true}),
        ),
        ListTile(
          title: const Text('Theme'),
          leading: const Icon(Icons.palette_outlined),
          onTap: () => showZenithThemeSheet(context),
        ),
        ListTile(
          title: const Text('Clear downloads'),
          subtitle: const Text('Installed APKs are removed automatically'),
          leading: const Icon(Icons.delete_outline),
          onTap: busy ? null : () => change('clear'),
        ),
        ListTile(
          title: const Text('GitHub releases'),
          subtitle: const Text('Beta · ARM64'),
          leading: const Icon(Icons.open_in_new),
          onTap: () => command('github'),
        ),
        if (apps.isNotEmpty)
          ListTile(
            title: const Text('About Center'),
            leading: const Icon(Icons.info_outline),
            onTap: () => details(apps.firstWhere((a) => a.self)),
          ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<ThemeController>();
    final colors = controller.theme;
    final updates = updateQueue(apps);
    final error = failure ?? state['error'] as String?;
    final checked = state['checked'] as int? ?? 0;
    final date = DateTime.fromMillisecondsSinceEpoch(checked);
    final local = MaterialLocalizations.of(context);
    final last = checked == 0
        ? 'Not checked yet'
        : 'Last check: ${local.formatShortDate(date)} · ${local.formatTimeOfDay(TimeOfDay.fromDateTime(date))}';
    final visible = apps
        .where(
          (a) =>
              (tab == 0 || a.update) &&
              a.name.toLowerCase().contains(search.text.trim().toLowerCase()),
        )
        .toList();
    final content = SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 12, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        ['Colibry Center', 'Updates', 'Settings'][tab],
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Theme',
                      icon: const Icon(Icons.palette_outlined),
                      onPressed: () => showZenithThemeSheet(context),
                    ),
                  ],
                ),
              ),
              if (active != null)
                ListTile(
                  title: Text('$queue$phase · ${active!.name}'),
                  subtitle: LinearProgressIndicator(
                    value: phase == 'Downloading'
                        ? received / active!.size
                        : null,
                  ),
                  trailing: phase == 'Downloading'
                      ? IconButton(
                          tooltip: 'Cancel download',
                          onPressed: () {
                            setState(() {
                              canceling = true;
                              phase = 'Canceling';
                            });
                            command('cancel');
                          },
                          icon: const Icon(Icons.close),
                        )
                      : null,
                ),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: refresh,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                    children: [
                      if (error != null)
                        ListTile(
                          leading: const Icon(Icons.error_outline),
                          title: Text(error),
                          trailing: failure == null
                              ? null
                              : IconButton(
                                  icon: const Icon(Icons.close),
                                  onPressed: () =>
                                      setState(() => failure = null),
                                ),
                        ),
                      if (tab == 2)
                        settings()
                      else ...[
                        GlassContainer(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'BETA   /   ARM64',
                                style: TextStyle(
                                  color: colors.secondary,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1.6,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                checking
                                    ? 'Checking GitHub…'
                                    : state['revision'] == 0 && checked > 0
                                    ? 'Waiting for the first beta'
                                    : checked == 0
                                    ? 'Explore the suite'
                                    : '${updates.length} ${updates.length == 1 ? 'update' : 'updates'}${state['error'] != null ? ' · cached' : ''}',
                                style: Theme.of(
                                  context,
                                ).textTheme.headlineSmall,
                              ),
                              Text(last),
                              const SizedBox(height: 14),
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                children: [
                                  FilledButton.icon(
                                    onPressed: busy ? null : refresh,
                                    icon: const Icon(Icons.refresh),
                                    label: const Text('Check for updates'),
                                  ),
                                  if (updates.isNotEmpty)
                                    OutlinedButton(
                                      onPressed: busy
                                          ? null
                                          : () => process(updates),
                                      child: const Text('Update all'),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        TextField(
                          controller: search,
                          onChanged: (_) => setState(() {}),
                          decoration: InputDecoration(
                            hintText: 'Search apps',
                            prefixIcon: const Icon(Icons.search),
                            suffixIcon: search.text.isEmpty
                                ? null
                                : IconButton(
                                    onPressed: () => setState(search.clear),
                                    icon: const Icon(Icons.close),
                                  ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        if (visible.isEmpty)
                          Text(
                            search.text.isNotEmpty
                                ? 'No matching apps'
                                : tab == 1
                                ? 'No updates to display'
                                : 'Loading library…',
                            textAlign: TextAlign.center,
                          ),
                        ...visible.map(tile),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return Scaffold(
      backgroundColor: colors.background,
      body: colors.isNothing
          ? content
          : ZenithAmbientBackground(
              background: colors.background,
              primary: colors.primary,
              secondary: colors.secondary,
              tertiary: colors.tertiary,
              reduceMotion:
                  controller.reduceMotion ||
                  MediaQuery.disableAnimationsOf(context),
              child: content,
            ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (i) => setState(() {
          tab = i;
          search.clear();
        }),
        destinations: [
          const NavigationDestination(icon: Icon(Icons.apps), label: 'Apps'),
          NavigationDestination(
            icon: Badge.count(
              count: updates.length,
              isLabelVisible: updates.isNotEmpty,
              child: const Icon(Icons.system_update_alt),
            ),
            label: 'Updates',
          ),
          const NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            label: 'Settings',
          ),
        ],
      ),
    );
  }
}
