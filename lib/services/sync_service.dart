import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import '../globals.dart';
import '../models/pantauan.dart';
import 'db_helper.dart';

/// Memantau koneksi dan menyinkronkan SQLite <-> Supabase.
class SyncService {
  SyncService._();
  static final SyncService instance = SyncService._();

  final online = ValueNotifier<bool>(true);
  final syncing = ValueNotifier<bool>(false);
  /// Dinaikkan setiap data lokal berubah agar halaman memuat ulang.
  final version = ValueNotifier<int>(0);
  StreamSubscription<List<ConnectivityResult>>? _sub;

  bool _isOnline(List<ConnectivityResult> r) =>
      r.any((e) => e != ConnectivityResult.none);

  void bump() => version.value++;

  Future<void> start() async {
    online.value = _isOnline(await Connectivity().checkConnectivity());
    await _sub?.cancel();
    _sub = Connectivity().onConnectivityChanged.listen((r) {
      final was = online.value;
      online.value = _isOnline(r);
      // jaringan pulih -> sinkron otomatis
      if (!was && online.value) syncNow();
    });
    if (online.value) syncNow(silent: true);
  }

  Future<void> stop() async {
    await _sub?.cancel();
    _sub = null;
  }

  void syncIfOnline() {
    if (online.value) syncNow(silent: true);
  }

  /// [silent] = true: tidak menampilkan Snackbar bila sukses.
  Future<void> syncNow({bool silent = false}) async {
    final user = supabase.auth.currentUser;
    if (user == null || syncing.value) return;
    syncing.value = true;
    try {
      final db = DbHelper.instance;

      // 1) PUSH: kirim semua data dirty (termasuk yang di-soft-delete)
      final pending = await db.pending(user.id);
      if (pending.isNotEmpty) {
        await supabase
            .from('monitoring_points')
            .upsert(pending.map((p) => p.toRemote()).toList());
        for (final p in pending) {
          await db.markSynced(p.id, p.updatedAt);
        }
      }

      // 2) PULL: ambil data server (RLS membatasi ke milik user ini)
      final remote = await supabase.from('monitoring_points').select();
      var pulled = 0;
      for (final m in remote) {
        final r = Pantauan.fromRemote(m);
        final local = await db.get(r.id);
        final changed = local == null ||
            (!local.dirty &&
                !DateTime.parse(local.updatedAt)
                    .isAtSameMomentAs(DateTime.parse(r.updatedAt)));
        if (changed) {
          await db.saveFromRemote(r);
          pulled++;
        }
      }

      bump();
      if (!silent) {
        showSnack('Sinkronisasi berhasil: ${pending.length} terkirim, '
            '$pulled diperbarui');
      }
    } catch (_) {
      showSnack('Sinkronisasi gagal. Data tetap aman di perangkat.',
          error: true);
    } finally {
      syncing.value = false;
    }
  }
}
