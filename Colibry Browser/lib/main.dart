import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'core/high_refresh_rate.dart';
import 'core/in_app_back.dart';
import 'core/theme/app_theme.dart';
import 'providers/bookmarks_controller.dart';
import 'providers/downloads_controller.dart';
import 'providers/history_controller.dart';
import 'providers/restrictions_controller.dart';
import 'providers/settings_controller.dart';
import 'providers/site_permissions_controller.dart';
import 'providers/tabs_controller.dart';
import 'providers/theme_controller.dart';
import 'services/storage_service.dart';
import 'ui/screens/browser_screen.dart';
import 'ui/widgets/animated_gradient_bg.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations(
      [DeviceOrientation.portraitUp, DeviceOrientation.portraitDown]);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: Colors.transparent,
  ));

  await HighRefreshRate.requestHighRefreshRate();

  final storage = await StorageService.instance();

  runApp(ZenithBrowserApp(storage: storage));
}

class ZenithBrowserApp extends StatelessWidget {
  final StorageService storage;
  const ZenithBrowserApp({super.key, required this.storage});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<ThemeController>(
            create: (_) => ThemeController(storage)),
        ChangeNotifierProvider<SettingsController>(
            create: (_) => SettingsController(storage)),
        ChangeNotifierProvider<TabsController>(
            create: (_) => TabsController(storage)..load()),
        ChangeNotifierProvider<BookmarksController>(
            create: (_) => BookmarksController(storage)),
        ChangeNotifierProvider<TopSitesController>(
            create: (_) => TopSitesController(storage)),
        ChangeNotifierProvider<HistoryController>(
            create: (_) => HistoryController(storage)),
        ChangeNotifierProvider<DownloadsController>(
            create: (_) => DownloadsController(storage)),
        ChangeNotifierProvider<RestrictionsController>(
            create: (_) => RestrictionsController(storage)),
        ChangeNotifierProvider<SitePermissionsController>(
            create: (_) => SitePermissionsController(storage)),
      ],
      child: Consumer<ThemeController>(
        builder: (context, theme, _) {
          return MaterialApp(
            title: 'Browser',
            debugShowCheckedModeBanner: false,
            navigatorKey: InAppBackHandler.rootNavigatorKey,
            navigatorObservers: [browserPageObserver],
            theme: GlassTheme.darkTheme,
            home: const AnimatedGradientBg(child: BrowserScreen()),
          );
        },
      ),
    );
  }
}
