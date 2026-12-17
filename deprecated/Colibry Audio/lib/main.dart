import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'engine/audio_controller.dart';
import 'ui/screens/home_screen.dart';
import 'ui/theme/app_theme.dart';
import 'ui/widgets/animated_gradient_bg.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    ChangeNotifierProvider(
      create: (_) => AudioController(),
      child: const ZenithAudioApp(),
    ),
  );
}

class ZenithAudioApp extends StatelessWidget {
  const ZenithAudioApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Audio',
      debugShowCheckedModeBanner: false,
      theme: GlassTheme.darkTheme,
      home: const AnimatedGradientBg(
        child: HomeScreen(),
      ),
    );
  }
}
