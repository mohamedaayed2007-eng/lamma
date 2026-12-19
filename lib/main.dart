import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'config.dart';
import 'core.dart';
import 'services/notifications.dart';
import 'theme.dart';
import 'screens/auth_screen.dart';
import 'screens/home_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await settings.load();
  await Supabase.initialize(url: supabaseUrl, anonKey: supabaseAnonKey);
  await Notifications.init();
  runApp(const LammaApp());
}

class LammaApp extends StatelessWidget {
  const LammaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: settings,
      builder: (context, _) => MaterialApp(
        title: 'لمّة',
        navigatorKey: navigatorKey,
        debugShowCheckedModeBanner: false,
        theme: buildTheme(Brightness.light),
        darkTheme: buildTheme(Brightness.dark),
        themeMode: settings.mode,
        builder: (context, child) =>
            Directionality(textDirection: TextDirection.rtl, child: child!),
        home: StreamBuilder<AuthState>(
          stream: sb.auth.onAuthStateChange,
          builder: (context, snap) {
            return sb.auth.currentSession == null
                ? const AuthScreen()
                : const HomeScreen();
          },
        ),
      ),
    );
  }
}
