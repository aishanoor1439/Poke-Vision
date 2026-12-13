import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

class FindRecord {
  final int id;
  final String label;
  final String? photoPath;
  final int createdAt;
  const FindRecord({
    required this.id,
    required this.label,
    required this.photoPath,
    required this.createdAt,
  });
}

/// The phone's own small database (SQLite). Nothing leaves the device.
class AppDb {
  AppDb._();
  static final AppDb instance = AppDb._();

  Database? _db;
  Future<Database>? _opening;

  Future<Database> get database async {
    final d = _db;
    if (d != null) return d;
    _opening ??= _open();
    _db = await _opening;
    return _db!;
  }

  Future<Database> _open() async {
    final dir = await getDatabasesPath();
    return openDatabase(
      p.join(dir, 'poke_vision.db'),
      version: 1,
      onCreate: (db, version) async {
        await db.execute('CREATE TABLE finds ('
            'id INTEGER PRIMARY KEY AUTOINCREMENT, '
            'label TEXT NOT NULL, '
            'photo_path TEXT, '
            'created_at INTEGER NOT NULL)');
        await db.execute('CREATE TABLE settings ('
            'key TEXT PRIMARY KEY, '
            'value TEXT)');
      },
    );
  }

  Future<int> addFind(String label, String photoPath) async {
    final db = await database;
    return db.insert('finds', {
      'label': label,
      'photo_path': photoPath,
      'created_at': DateTime.now().millisecondsSinceEpoch,
    });
  }

  /// Newest first
  Future<List<FindRecord>> allFinds() async {
    final db = await database;
    final rows = await db.query('finds', orderBy: 'created_at DESC');
    return [
      for (final r in rows)
        FindRecord(
          id: r['id'] as int,
          label: r['label'] as String,
          photoPath: r['photo_path'] as String?,
          createdAt: r['created_at'] as int,
        ),
    ];
  }

  Future<void> deleteAllFinds() async {
    final db = await database;
    await db.delete('finds');
  }

  Future<String?> getSetting(String key) async {
    final db = await database;
    final rows = await db.query('settings',
        where: 'key = ?', whereArgs: [key], limit: 1);
    if (rows.isEmpty) return null;
    return rows.first['value'] as String?;
  }

  Future<void> setSetting(String key, String value) async {
    final db = await database;
    await db.insert('settings', {'key': key, 'value': value},
        conflictAlgorithm: ConflictAlgorithm.replace);
  }
}