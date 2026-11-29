import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'data/backend.dart';
import 'intro/splash_screen.dart';
import 'theme/odyssey_theme.dart';
import 'theme/theme_host.dart';
import 'widgets/map_bits.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  // Restores the saved session too, so signed-in people skip log in.
  final backend = Backend.init();
  AppColors.use(await ThemePrefs.load() ? darkPalette : lightPalette);
  MapLook.restore();
  await backend;
  runApp(const OdysseyApp());
}

class OdysseyApp extends StatelessWidget {
  const OdysseyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ThemeHost(
      builder: (context) => MaterialApp(
        title: 'Odyssey',
        debugShowCheckedModeBanner: false,
        theme: buildOdysseyTheme(),
        home: const SplashScreen(),
      ),
    );
  }
}
