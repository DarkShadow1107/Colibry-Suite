import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:zenith_ui/zenith_ui.dart';

import 'screens/home_screen.dart';
import 'services/game_stats_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final themeController = ThemeController();
  await Future.wait([themeController.init(), gameStats.init()]);
  runApp(GameCenterApp(themeController: themeController));
}

class GameCenterApp extends StatelessWidget {
  final ThemeController themeController;

  const GameCenterApp({super.key, required this.themeController});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider.value(
      value: themeController,
      child: Consumer<ThemeController>(
        builder: (context, controller, _) {
          final colors = controller.theme;
          return MaterialApp(
            title: 'Game Center',
            debugShowCheckedModeBanner: false,
            theme: ThemeData(
              brightness: Brightness.dark,
              useMaterial3: true,
              scaffoldBackgroundColor: colors.background,
              colorScheme: ColorScheme.dark(
                primary: colors.secondary,
                secondary: colors.primary,
                surface: colors.backgroundCard,
              ),
              splashFactory: InkSparkle.splashFactory,
              visualDensity: VisualDensity.standard,
            ),
            home: const GameCenterHome(),
          );
        },
      ),
    );
  }
}
