import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final messengerKey = GlobalKey<ScaffoldMessengerState>();
SupabaseClient get supabase => Supabase.instance.client;

/// Snackbar global (dipakai juga oleh sinkronisasi otomatis di latar belakang).
void showSnack(
  String msg, {
  bool error = false,
  String? actionLabel,
  VoidCallback? onAction,
  Duration duration = const Duration(seconds: 4),
}) {
  messengerKey.currentState
    ?..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(msg),
      duration: duration,
      behavior: SnackBarBehavior.floating,
      backgroundColor: error ? Colors.red.shade700 : null,
      action: actionLabel == null
          ? null
          : SnackBarAction(label: actionLabel, onPressed: onAction ?? () {}),
    ));
}

/// Mode gelap, disimpan di SharedPreferences.
class ThemeController {
  static final mode = ValueNotifier<ThemeMode>(ThemeMode.light);
  static const _key = 'dark_mode';

  static Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    mode.value = (p.getBool(_key) ?? false) ? ThemeMode.dark : ThemeMode.light;
  }

  static Future<void> setDark(bool v) async {
    mode.value = v ? ThemeMode.dark : ThemeMode.light;
    final p = await SharedPreferences.getInstance();
    await p.setBool(_key, v);
  }
}
