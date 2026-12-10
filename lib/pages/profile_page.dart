import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../globals.dart';
import '../models/pantauan.dart';
import '../services/db_helper.dart';
import '../services/sync_service.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  int _total = 0;
  int _pending = 0;
  Map<String, int> _byLevel = {};
  bool _loggingOut = false;

  @override
  void initState() {
    super.initState();
    _load();
    SyncService.instance.version.addListener(_load);
  }

  @override
  void dispose() {
    SyncService.instance.version.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final uid = supabase.auth.currentUser?.id;
    if (uid == null) return;

    final results = await Future.wait([
      DbHelper.instance.countActive(uid),
      DbHelper.instance.countPending(uid),
      DbHelper.instance.countByLevel(uid),
    ]);

    if (!mounted) return;
    setState(() {
      _total = results[0] as int;
      _pending = results[1] as int;
      _byLevel = results[2] as Map<String, int>;
    });
  }

  Future<void> _logout() async {
    if (_loggingOut) return;

    final warn = _pending > 0
        ? 'Masih ada $_pending data yang belum tersinkron. '
            'Data tetap tersimpan di perangkat dan dikirim saat Anda login lagi '
            'dengan jaringan tersedia. Tetap keluar?'
        : 'Yakin ingin keluar dari akun?';

    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Keluar'),
        content: Text(warn),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    setState(() => _loggingOut = true);
    try {
      if (SyncService.instance.online.value) {
        await supabase.auth.signOut().timeout(const Duration(seconds: 5));
      } else {
        await supabase.auth.signOut(scope: SignOutScope.local);
      }
    } catch (_) {
      await supabase.auth.signOut(scope: SignOutScope.local);
    } finally {
      if (mounted) setState(() => _loggingOut = false);
    }
  }

  String _displayName(User? user) {
    final rawName = user?.userMetadata?['name'];
    if (rawName is String && rawName.trim().isNotEmpty) {
      return rawName.trim();
    }
    return 'Relawan';
  }

  @override
  Widget build(BuildContext context) {
    final user = supabase.auth.currentUser;
    final s = SyncService.instance;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Center(
          child: CircleAvatar(radius: 44, child: Icon(Icons.person, size: 44)),
        ),
        const SizedBox(height: 12),
        Center(
          child: Text(
            _displayName(user),
            style: Theme.of(context).textTheme.titleLarge,
          ),
        ),
        Center(child: Text(user?.email ?? '-')),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Statistik lokal (SQLite)',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Text('Total pemantauan: $_total'),
                Text('Menunggu sinkronisasi: $_pending'),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final l in kLevels)
                      Chip(
                        avatar: CircleAvatar(backgroundColor: levelColor(l)),
                        label: Text('$l: ${_byLevel[l] ?? 0}'),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
        ValueListenableBuilder<ThemeMode>(
          valueListenable: ThemeController.mode,
          builder: (_, mode, _) => SwitchListTile(
            secondary: const Icon(Icons.dark_mode),
            title: const Text('Mode Gelap'),
            subtitle: const Text('Nyaman untuk bertugas malam hari'),
            value: mode == ThemeMode.dark,
            onChanged: ThemeController.setDark,
          ),
        ),
        ListenableBuilder(
          listenable: Listenable.merge([s.online, s.syncing]),
          builder: (_, _) => ListTile(
            leading: s.syncing.value
                ? const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.sync),
            title: const Text('Sinkronkan sekarang'),
            subtitle: Text(
              s.syncing.value
                  ? 'Sedang menyinkronkan data...'
                  : s.online.value
                      ? 'Kirim data pending ke Supabase'
                      : 'Offline: sinkronisasi menunggu jaringan',
            ),
            enabled: s.online.value && !s.syncing.value,
            onTap: () => s.syncNow(),
          ),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          icon: _loggingOut
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.logout),
          label: Text(_loggingOut ? 'Sedang keluar...' : 'Keluar'),
          onPressed: _loggingOut ? null : _logout,
        ),
      ],
    );
  }
}