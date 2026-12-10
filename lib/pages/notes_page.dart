import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import '../globals.dart';
import '../models/pantauan.dart';
import '../services/db_helper.dart';
import '../services/sync_service.dart';

/// Dialog tambah / edit titik pantau (CREATE & UPDATE, offline).
Future<void> showPantauanDialog(BuildContext context, {Pantauan? item}) async {
  final uid = supabase.auth.currentUser?.id;
  if (uid == null) return;
  final form = GlobalKey<FormState>();
  final title = TextEditingController(text: item?.title);
  final content = TextEditingController(text: item?.content);
  String level = item?.level ?? kLevels.first;

  final saved = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setS) => AlertDialog(
        title: Text(item == null ? 'Catat Pemantauan' : 'Edit Pemantauan'),
        content: Form(
          key: form,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextFormField(
                controller: title,
                decoration:
                    const InputDecoration(labelText: 'Nama sungai / lokasi'),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Nama lokasi wajib diisi'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: content,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Status siaga / ketinggian air',
                  hintText: 'mis. Tinggi muka air 120 cm',
                ),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Isi pemantauan wajib diisi'
                    : null,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: level,
                decoration: const InputDecoration(labelText: 'Tingkat status'),
                items: kLevels
                    .map((l) => DropdownMenuItem(value: l, child: Text(l)))
                    .toList(),
                onChanged: (v) => setS(() => level = v!),
              ),
            ]),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal')),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) Navigator.pop(ctx, true);
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    ),
  );
  if (saved != true) return;

  final now = DateTime.now().toUtc().toIso8601String();
  final data = item == null
      ? Pantauan(
          id: const Uuid().v4(),
          userId: uid,
          title: title.text.trim(),
          content: content.text.trim(),
          level: level,
          date: DateFormat('yyyy-MM-dd').format(DateTime.now()),
          dirty: true, // belum tersinkron
          deleted: false,
          updatedAt: now,
        )
      : item.copyWith(
          title: title.text.trim(),
          content: content.text.trim(),
          level: level,
          dirty: true,
          updatedAt: now,
        );

  await DbHelper.instance.save(data); // SQLite dulu, jaringan belakangan
  SyncService.instance.bump();

  final on = SyncService.instance.online.value;
  showSnack(item == null
      ? (on
          ? 'Pemantauan ditambahkan'
          : 'Disimpan offline, akan disinkronkan saat online')
      : (on
          ? 'Pemantauan diperbarui'
          : 'Perubahan disimpan offline, akan disinkronkan saat online'));
  SyncService.instance.syncIfOnline();
}

class NotesPage extends StatefulWidget {
  const NotesPage({super.key});
  @override
  State<NotesPage> createState() => _NotesPageState();
}

class _NotesPageState extends State<NotesPage> {
  final _search = TextEditingController();
  List<Pantauan> _items = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
    SyncService.instance.version.addListener(_load);
  }

  @override
  void dispose() {
    SyncService.instance.version.removeListener(_load);
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final uid = supabase.auth.currentUser?.id;
    if (uid == null) return;
    final d = await DbHelper.instance.getAll(uid, query: _search.text.trim());
    if (!mounted) return;
    setState(() {
      _items = d;
      _loading = false;
    });
  }

  // DELETE (soft) + Snackbar UNDO
  Future<void> _delete(Pantauan p) async {
    await DbHelper.instance.setDeleted(p.id, true);
    SyncService.instance.bump();
    showSnack(
      '"${p.title}" dihapus',
      actionLabel: 'UNDO',
      duration: const Duration(seconds: 5),
      onAction: () async {
        await DbHelper.instance.setDeleted(p.id, false);
        SyncService.instance.bump();
        SyncService.instance.syncIfOnline();
      },
    );
    SyncService.instance.syncIfOnline();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.add),
        label: const Text('Catat'),
        onPressed: () => showPantauanDialog(context),
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: TextField(
            controller: _search,
            decoration: const InputDecoration(
                hintText: 'Cari lokasi / status',
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder()),
            onChanged: (_) => _load(),
          ),
        ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _items.isEmpty
                  ? const Center(child: Text('Belum ada data pemantauan'))
                  : ListView.builder(
                      padding: const EdgeInsets.only(bottom: 88),
                      itemCount: _items.length,
                      itemBuilder: (_, i) {
                        final p = _items[i];
                        return Dismissible(
                          key: ValueKey(p.id),
                          direction: DismissDirection.endToStart,
                          background: Container(
                            color: Colors.red,
                            alignment: Alignment.centerRight,
                            padding: const EdgeInsets.only(right: 24),
                            child: const Icon(Icons.delete, color: Colors.white),
                          ),
                          onDismissed: (_) {
                            setState(() => _items.removeAt(i));
                            _delete(p);
                          },
                          child: Card(
                            margin: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 4),
                            child: ListTile(
                              onTap: () => showPantauanDialog(context, item: p),
                              leading: CircleAvatar(
                                  backgroundColor: levelColor(p.level),
                                  child: const Icon(Icons.water_drop,
                                      color: Colors.white)),
                              title: Text(p.title,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold)),
                              subtitle:
                                  Text('${p.content}\n${p.level} • ${p.date}'),
                              isThreeLine: true,
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Tooltip(
                                    message: p.dirty
                                        ? 'Menunggu sinkronisasi'
                                        : 'Sudah tersinkron',
                                    child: Icon(
                                      p.dirty
                                          ? Icons.cloud_upload
                                          : Icons.cloud_done,
                                      color: p.dirty
                                          ? Colors.orange
                                          : Colors.green,
                                    ),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.delete,
                                        color: Colors.red),
                                    onPressed: () => _delete(p),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
        ),
      ]),
    );
  }
}
