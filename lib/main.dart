import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'auth/auth_screen.dart';
import 'theme/odyssey_theme.dart';
import 'theme/theme_host.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  // Fetch the fonts straight away so first screens draw in the right faces.
  OdysseyType.warmUp().ignore();
  AppColors.use(await ThemePrefs.load() ? darkPalette : lightPalette);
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
        home: const AuthScreen(),
      ),
    );
  }
}
