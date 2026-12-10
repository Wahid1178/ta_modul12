import 'package:flutter/material.dart';
import '../globals.dart';
import '../models/pantauan.dart';
import '../services/db_helper.dart';
import '../services/sync_service.dart';
import 'notes_page.dart';
import 'profile_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _index = 0;

  @override
  void initState() {
    super.initState();
    SyncService.instance.start();
  }

  @override
  void dispose() {
    SyncService.instance.stop();
    super.dispose();
  }

  static const _titles = ['Beranda', 'Titik Pantau', 'Profil'];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_titles[_index]),
        actions: const [_StatusChip()],
      ),
      // IndexedStack: filter pencarian tidak hilang saat pindah tab
      body: IndexedStack(index: _index, children: [
        _Dashboard(onSeeAll: () => setState(() => _index = 1)),
        const NotesPage(),
        const ProfilePage(),
      ]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home), label: 'Beranda'),
          NavigationDestination(icon: Icon(Icons.water), label: 'Laporan'),
          NavigationDestination(icon: Icon(Icons.person), label: 'Profil'),
        ],
      ),
    );
  }
}

/// Indikator Online/Offline di AppBar.
class _StatusChip extends StatelessWidget {
  const _StatusChip();

  @override
  Widget build(BuildContext context) {
    final s = SyncService.instance;
    return ListenableBuilder(
      listenable: Listenable.merge([s.online, s.syncing]),
      builder: (_, __) {
        final on = s.online.value;
        return Padding(
          padding: const EdgeInsets.only(right: 12),
          child: Chip(
            visualDensity: VisualDensity.compact,
            avatar: s.syncing.value
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : Icon(on ? Icons.wifi : Icons.wifi_off,
                    size: 18, color: on ? Colors.green : Colors.red),
            label: Text(s.syncing.value
                ? 'Sinkron...'
                : on
                    ? 'Online'
                    : 'Offline'),
          ),
        );
      },
    );
  }
}

class _Dashboard extends StatefulWidget {
  const _Dashboard({required this.onSeeAll});
  final VoidCallback onSeeAll;
  @override
  State<_Dashboard> createState() => _DashboardState();
}

class _DashboardState extends State<_Dashboard> {
  int _total = 0;
  int _pending = 0;
  List<Pantauan> _recent = [];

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
    final items = await DbHelper.instance.getAll(uid);
    final pending = await DbHelper.instance.countPending(uid);
    if (!mounted) return;
    setState(() {
      _total = items.length;
      _pending = pending;
      _recent = items.take(5).toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = SyncService.instance;
    final cs = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Halo, ${supabase.auth.currentUser?.userMetadata?['name'] ?? supabase.auth.currentUser?.email ?? 'Relawan'}',
            style: Theme.of(context).textTheme.titleLarge),
        const Text('Ringkasan pemantauan air dan titik banjir'),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(
            child: Card(
              color: cs.primaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(children: [
                  Text('$_total',
                      style: Theme.of(context)
                          .textTheme
                          .headlineMedium
                          ?.copyWith(fontWeight: FontWeight.bold)),
                  const Text('Total pemantauan'),
                ]),
              ),
            ),
          ),
          Expanded(
            child: Card(
              color: _pending > 0
                  ? Colors.orange.shade100
                  : Colors.green.shade100,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(children: [
                  Text('$_pending',
                      style: Theme.of(context)
                          .textTheme
                          .headlineMedium
                          ?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: Colors.black87)),
                  const Text('Pending sync',
                      style: TextStyle(color: Colors.black87)),
                ]),
              ),
            ),
          ),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
            child: FilledButton.icon(
              icon: const Icon(Icons.add),
              label: const Text('Catat Pemantauan'),
              onPressed: () => showPantauanDialog(context),
            ),
          ),
          const SizedBox(width: 8),
          ListenableBuilder(
            listenable: Listenable.merge([s.online, s.syncing]),
            builder: (_, __) => OutlinedButton.icon(
              icon: const Icon(Icons.sync),
              label: const Text('Sinkronkan'),
              onPressed: (s.online.value && !s.syncing.value)
                  ? () => s.syncNow()
                  : null,
            ),
          ),
        ]),
        const SizedBox(height: 16),
        Row(children: [
          Text('Pemantauan terbaru',
              style: Theme.of(context).textTheme.titleMedium),
          const Spacer(),
          TextButton(onPressed: widget.onSeeAll, child: const Text('Lihat semua')),
        ]),
        if (_recent.isEmpty)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: Text('Belum ada data pemantauan')),
          ),
        for (final p in _recent)
          Card(
            child: ListTile(
              leading: CircleAvatar(
                  backgroundColor: levelColor(p.level),
                  child: const Icon(Icons.water_drop, color: Colors.white)),
              title: Text(p.title),
              subtitle: Text('${p.content}\n${p.level} • ${p.date}'),
              isThreeLine: true,
              trailing: Icon(
                p.dirty ? Icons.cloud_upload : Icons.cloud_done,
                color: p.dirty ? Colors.orange : Colors.green,
              ),
            ),
          ),
      ],
    );
  }
}
