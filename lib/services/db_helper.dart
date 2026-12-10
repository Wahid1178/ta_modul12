import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import '../models/pantauan.dart';

/// Penyimpanan lokal SQLite (offline-first).
class DbHelper {
  DbHelper._();
  static final DbHelper instance = DbHelper._();
  static Database? _db;

  Future<Database> get db async => _db ??= await _open();

  Future<Database> _open() async {
    final path = join(await getDatabasesPath(), 'silapor_air.db');
    return openDatabase(
      path,
      version: 1,
      onCreate: (d, v) => d.execute('''
        CREATE TABLE notes(
          id         TEXT PRIMARY KEY,
          user_id    TEXT NOT NULL,
          title      TEXT NOT NULL,
          content    TEXT NOT NULL,
          level      TEXT NOT NULL,
          date       TEXT NOT NULL,
          dirty      INTEGER NOT NULL DEFAULT 1,
          deleted    INTEGER NOT NULL DEFAULT 0,
          updated_at TEXT NOT NULL
        )
      '''),
    );
  }

  // READ (hanya data milik user yang sedang login, belum dihapus)
  Future<List<Pantauan>> getAll(String userId, {String query = ''}) async {
    final d = await db;
    final q = '%$query%';
    final rows = await d.query(
      'notes',
      where: 'user_id = ? AND deleted = 0 AND (title LIKE ? OR content LIKE ?)',
      whereArgs: [userId, q, q],
      orderBy: 'updated_at DESC',
    );
    return rows.map(Pantauan.fromMap).toList();
  }

  Future<Pantauan?> get(String id) async {
    final d = await db;
    final rows = await d.query('notes', where: 'id = ?', whereArgs: [id]);
    return rows.isEmpty ? null : Pantauan.fromMap(rows.first);
  }

  // CREATE & UPDATE (dirty = 1 diatur oleh pemanggil)
  Future<void> save(Pantauan p) async {
    final d = await db;
    await d.insert('notes', p.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  // DELETE (soft) dan UNDO
  Future<void> setDeleted(String id, bool deleted) async {
    final d = await db;
    await d.update(
      'notes',
      {
        'deleted': deleted ? 1 : 0,
        'dirty': 1,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  // ---- bantuan sinkronisasi ----
  Future<List<Pantauan>> pending(String userId) async {
    final d = await db;
    final rows = await d.query('notes',
        where: 'user_id = ? AND dirty = 1', whereArgs: [userId]);
    return rows.map(Pantauan.fromMap).toList();
  }

  /// Tandai bersih hanya bila baris belum berubah sejak dikirim.
  Future<void> markSynced(String id, String updatedAt) async {
    final d = await db;
    await d.update('notes', {'dirty': 0},
        where: 'id = ? AND updated_at = ?', whereArgs: [id, updatedAt]);
  }

  Future<void> saveFromRemote(Pantauan p) => save(p);

  // ---- statistik ----
  Future<int> countActive(String userId) async {
    final d = await db;
    return Sqflite.firstIntValue(await d.rawQuery(
            'SELECT COUNT(*) FROM notes WHERE user_id = ? AND deleted = 0',
            [userId])) ??
        0;
  }

  Future<int> countPending(String userId) async {
    final d = await db;
    return Sqflite.firstIntValue(await d.rawQuery(
            'SELECT COUNT(*) FROM notes WHERE user_id = ? AND dirty = 1',
            [userId])) ??
        0;
  }

  Future<Map<String, int>> countByLevel(String userId) async {
    final d = await db;
    final rows = await d.rawQuery(
        'SELECT level, COUNT(*) AS c FROM notes '
        'WHERE user_id = ? AND deleted = 0 GROUP BY level',
        [userId]);
    return {for (final r in rows) r['level'] as String: r['c'] as int};
  }
}
