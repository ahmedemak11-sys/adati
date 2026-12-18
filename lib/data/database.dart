import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import '../models/prayer.dart';

/// سجل الصلوات، محفوظ على الموبايل بس (من غير نت).
class AppDatabase {
  AppDatabase._();
  static final AppDatabase instance = AppDatabase._();

  Database? _db;

  Future<Database> get db async {
    return _db ??= await openDatabase(
      join(await getDatabasesPath(), 'adati.db'),
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE prayer_log (
            day TEXT NOT NULL,
            prayer TEXT NOT NULL,
            status TEXT NOT NULL,
            logged_at INTEGER NOT NULL,
            PRIMARY KEY (day, prayer)
          )
        ''');
      },
    );
  }

  Future<void> setPrayerStatus(String day, Prayer prayer, PrayerStatus status) async {
    await (await db).insert(
      'prayer_log',
      {
        'day': day,
        'prayer': prayer.name,
        'status': status.name,
        'logged_at': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> clearPrayerStatus(String day, Prayer prayer) async {
    await (await db).delete('prayer_log',
        where: 'day = ? AND prayer = ?', whereArgs: [day, prayer.name]);
  }

  Future<Map<Prayer, PrayerStatus>> statusesForDay(String day) async {
    final rows = await (await db)
        .query('prayer_log', where: 'day = ?', whereArgs: [day]);
    return {
      for (final r in rows)
        Prayer.values.byName(r['prayer'] as String):
            PrayerStatus.values.byName(r['status'] as String),
    };
  }

  /// كل الأيام المسجلة بين تاريخين (شاملين).
  Future<Map<String, Map<Prayer, PrayerStatus>>> statusesBetween(
      String fromDay, String toDay) async {
    final rows = await (await db).query('prayer_log',
        where: 'day >= ? AND day <= ?', whereArgs: [fromDay, toDay]);
    final out = <String, Map<Prayer, PrayerStatus>>{};
    for (final r in rows) {
      out.putIfAbsent(r['day'] as String, () => {})[
              Prayer.values.byName(r['prayer'] as String)] =
          PrayerStatus.values.byName(r['status'] as String);
    }
    return out;
  }
}
