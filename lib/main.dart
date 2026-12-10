import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'globals.dart';
import 'pages/auth_page.dart';
import 'pages/home_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(
    url: 'https://ejlxwxsleknifvagudbc.supabase.co', 
    anonKey: 'sb_publishable_r-NB6r4P2Oj1cwL9sj5yMg_R0fb1C1-', 
  );
  await ThemeController.load();
  runApp(const SiLaporApp());
}

ThemeData _theme(Brightness b) => ThemeData(
      useMaterial3: true,
      brightness: b,
      colorSchemeSeed: const Color(0xFF0B7A9C),
      inputDecorationTheme:
          const InputDecorationTheme(border: OutlineInputBorder()),
    );

class SiLaporApp extends StatelessWidget {
  const SiLaporApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: ThemeController.mode,
      builder: (_, mode, __) => MaterialApp(
        title: 'Pantau Air & Banjir',
        debugShowCheckedModeBanner: false,
        scaffoldMessengerKey: messengerKey,
        theme: _theme(Brightness.light),
        darkTheme: _theme(Brightness.dark),
        themeMode: mode,
        home: const AuthGate(),
      ),
    );
  }
}

/// Sesi tersimpan di perangkat, jadi aplikasi tetap terbuka saat offline.
/// ValueKey(user.id) membuat state halaman dibuat ulang saat ganti akun.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AuthState>(
      stream: supabase.auth.onAuthStateChange,
      builder: (context, _) {
        final session = supabase.auth.currentSession;
        if (session == null) return const AuthPage();
        return HomePage(key: ValueKey(session.user.id));
      },
    );
  }
}
