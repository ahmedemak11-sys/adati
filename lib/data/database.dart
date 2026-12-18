import 'package:flutter/foundation.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import '../models/entities.dart';
import '../models/prayer.dart';
import 'azkar_data.dart';

/// كل بيانات التطبيق، محفوظة على الموبايل بس (من غير نت).
class AppDatabase {
  AppDatabase._();
  static final AppDatabase instance = AppDatabase._();

  Database? _db;

  /// للاختبارات بس: مسار قاعدة بيانات تانية.
  @visibleForTesting
  String? overridePath;

  Future<Database> get db async {
    return _db ??= await openDatabase(
      overridePath ?? join(await getDatabasesPath(), 'adati.db'),
      version: 2,
      onCreate: (db, version) async {
        await _createV1(db);
        await _createV2(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) await _createV2(db);
      },
    );
  }

  /// لما نقفل القاعدة (للاستيراد من نسخة احتياطية).
  Future<void> close() async {
    await _db?.close();
    _db = null;
  }

  static Future<void> _createV1(Database db) async {
    await db.execute('''
      CREATE TABLE prayer_log (
        day TEXT NOT NULL,
        prayer TEXT NOT NULL,
        status TEXT NOT NULL,
        logged_at INTEGER NOT NULL,
        PRIMARY KEY (day, prayer)
      )''');
  }

  static Future<void> _createV2(Database db) async {
    await db.execute('''
      CREATE TABLE azkar (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        category TEXT NOT NULL,
        seed_key TEXT,
        text TEXT NOT NULL,
        count INTEGER NOT NULL,
        virtue TEXT,
        source TEXT,
        sort INTEGER NOT NULL DEFAULT 0
      )''');
    await db.execute('''
      CREATE TABLE azkar_log (
        day TEXT NOT NULL,
        zikr_id INTEGER NOT NULL,
        done INTEGER NOT NULL,
        PRIMARY KEY (day, zikr_id)
      )''');
    await db.execute('''
      CREATE TABLE quran_log (
        day TEXT PRIMARY KEY,
        pages INTEGER NOT NULL,
        last_page INTEGER NOT NULL
      )''');
    await db.execute('''
      CREATE TABLE habits (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        icon TEXT,
        kind TEXT NOT NULL,
        target INTEGER NOT NULL,
        unit TEXT,
        weekdays TEXT NOT NULL,
        reminder TEXT,
        sort INTEGER NOT NULL DEFAULT 0
      )''');
    await db.execute('''
      CREATE TABLE habit_log (
        day TEXT NOT NULL,
        habit_id INTEGER NOT NULL,
        value INTEGER NOT NULL,
        PRIMARY KEY (day, habit_id)
      )''');
    await _seedAzkar(db);
  }

  static Future<void> _seedAzkar(Database db) async {
    final batch = db.batch();
    var sort = 0;
    for (final z in azkarSeeds) {
      sort++;
      if (z.when != 'evening') {
        batch.insert('azkar', {
          'category': 'morning',
          'seed_key': z.key,
          'text': z.morning,
          'count': z.count,
          'virtue': z.virtue,
          'source': z.source,
          'sort': sort,
        });
      }
      if (z.when != 'morning') {
        batch.insert('azkar', {
          'category': 'evening',
          'seed_key': z.key,
          'text': z.evening ?? z.morning,
          'count': z.count,
          'virtue': z.virtue,
          'source': z.source,
          'sort': sort,
        });
      }
    }
    sort = 0;
    for (final z in personalSeeds) {
      sort++;
      batch.insert('azkar', {
        'category': 'personal',
        'seed_key': z.key,
        'text': z.morning,
        'count': z.count,
        'virtue': z.virtue,
        'source': z.source,
        'sort': sort,
      });
    }
    await batch.commit(noResult: true);
  }

  // ───────────── الصلاة ─────────────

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

  Future<Map<Prayer, PrayerStatus>> statusesForDay(String day) async =>
      (await statusesBetween(day, day))[day] ?? {};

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

  // ───────────── الأذكار ─────────────

  Future<List<Zikr>> azkar(AzkarCategory c) async {
    final rows = await (await db).query('azkar',
        where: 'category = ?', whereArgs: [c.name], orderBy: 'sort, id');
    return rows.map(Zikr.fromRow).toList();
  }

  Future<int> addZikr(AzkarCategory c, String text, int count,
      {String virtue = '', String source = ''}) async {
    final d = await db;
    final maxSort = Sqflite.firstIntValue(await d.rawQuery(
            'SELECT MAX(sort) FROM azkar WHERE category = ?', [c.name])) ??
        0;
    return d.insert('azkar', {
      'category': c.name,
      'text': text,
      'count': count,
      'virtue': virtue,
      'source': source,
      'sort': maxSort + 1,
    });
  }

  Future<void> updateZikr(Zikr z) async {
    await (await db).update(
        'azkar',
        {
          'text': z.text,
          'count': z.count,
          'virtue': z.virtue,
          'source': z.source,
          'sort': z.sort,
        },
        where: 'id = ?',
        whereArgs: [z.id]);
  }

  Future<void> deleteZikr(int id) async {
    final d = await db;
    await d.delete('azkar', where: 'id = ?', whereArgs: [id]);
    await d.delete('azkar_log', where: 'zikr_id = ?', whereArgs: [id]);
  }

  Future<void> setZikrDone(String day, int zikrId, int done) async {
    await (await db).insert(
        'azkar_log', {'day': day, 'zikr_id': zikrId, 'done': done},
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  /// عدّ كل ذكر في يوم: zikrId → العدد اللي اتعمل.
  Future<Map<int, int>> azkarDone(String day) async {
    final rows = await (await db)
        .query('azkar_log', where: 'day = ?', whereArgs: [day]);
    return {for (final r in rows) r['zikr_id'] as int: r['done'] as int};
  }

  /// day → (zikrId → العدد) لكل الأيام بين تاريخين.
  Future<Map<String, Map<int, int>>> azkarDoneBetween(String fromDay, String toDay) async {
    final rows = await (await db).query('azkar_log',
        where: 'day >= ? AND day <= ?', whereArgs: [fromDay, toDay]);
    final out = <String, Map<int, int>>{};
    for (final r in rows) {
      out.putIfAbsent(r['day'] as String, () => {})[r['zikr_id'] as int] = r['done'] as int;
    }
    return out;
  }

  /// الأيام اللي اتكملت فيها كل أذكار فئة معينة، بين تاريخين.
  Future<Set<String>> azkarCompletedDays(
      AzkarCategory c, String fromDay, String toDay) async {
    final rows = await (await db).rawQuery('''
      SELECT l.day AS day, COUNT(*) AS n
      FROM azkar_log l JOIN azkar a ON a.id = l.zikr_id
      WHERE a.category = ? AND l.day >= ? AND l.day <= ? AND l.done >= a.count
      GROUP BY l.day''', [c.name, fromDay, toDay]);
    final total = Sqflite.firstIntValue(await (await db).rawQuery(
            'SELECT COUNT(*) FROM azkar WHERE category = ?', [c.name])) ??
        0;
    if (total == 0) return {};
    return {
      for (final r in rows)
        if ((r['n'] as int) >= total) r['day'] as String
    };
  }

  // ───────────── القرآن ─────────────

  Future<QuranEntry?> quranFor(String day) async {
    final rows = await (await db)
        .query('quran_log', where: 'day = ?', whereArgs: [day]);
    if (rows.isEmpty) return null;
    final r = rows.first;
    return QuranEntry(day, r['pages'] as int, r['last_page'] as int);
  }

  Future<void> setQuran(String day, int pages, int lastPage) async {
    final d = await db;
    if (pages <= 0) {
      await d.delete('quran_log', where: 'day = ?', whereArgs: [day]);
      return;
    }
    await d.insert(
        'quran_log', {'day': day, 'pages': pages, 'last_page': lastPage},
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<List<QuranEntry>> quranBetween(String fromDay, String toDay) async {
    final rows = await (await db).query('quran_log',
        where: 'day >= ? AND day <= ?',
        whereArgs: [fromDay, toDay],
        orderBy: 'day');
    return [
      for (final r in rows)
        QuranEntry(r['day'] as String, r['pages'] as int, r['last_page'] as int)
    ];
  }

  // ───────────── العادات ─────────────

  Future<List<Habit>> habits() async {
    final rows = await (await db).query('habits', orderBy: 'sort, id');
    return rows.map(Habit.fromRow).toList();
  }

  Future<int> saveHabit(Habit h) async {
    final d = await db;
    if (h.id == null) {
      h.sort = (Sqflite.firstIntValue(
                  await d.rawQuery('SELECT MAX(sort) FROM habits')) ??
              0) +
          1;
      return h.id = await d.insert('habits', h.toRow());
    }
    await d.update('habits', h.toRow(), where: 'id = ?', whereArgs: [h.id]);
    return h.id!;
  }

  Future<void> deleteHabit(int id) async {
    final d = await db;
    await d.delete('habits', where: 'id = ?', whereArgs: [id]);
    await d.delete('habit_log', where: 'habit_id = ?', whereArgs: [id]);
  }

  Future<void> setHabitValue(String day, int habitId, int value) async {
    final d = await db;
    if (value <= 0) {
      await d.delete('habit_log',
          where: 'day = ? AND habit_id = ?', whereArgs: [day, habitId]);
      return;
    }
    await d.insert(
        'habit_log', {'day': day, 'habit_id': habitId, 'value': value},
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<Map<int, int>> habitValues(String day) async {
    final rows = await (await db)
        .query('habit_log', where: 'day = ?', whereArgs: [day]);
    return {for (final r in rows) r['habit_id'] as int: r['value'] as int};
  }

  /// day → (habitId → value)
  Future<Map<String, Map<int, int>>> habitValuesBetween(
      String fromDay, String toDay) async {
    final rows = await (await db).query('habit_log',
        where: 'day >= ? AND day <= ?', whereArgs: [fromDay, toDay]);
    final out = <String, Map<int, int>>{};
    for (final r in rows) {
      out.putIfAbsent(r['day'] as String, () => {})[r['habit_id'] as int] =
          r['value'] as int;
    }
    return out;
  }

  // ───────────── النسخ الاحتياطي ─────────────

  static const backupTables = [
    'prayer_log',
    'azkar',
    'azkar_log',
    'quran_log',
    'habits',
    'habit_log',
  ];

  Future<Map<String, List<Map<String, Object?>>>> dumpAll() async {
    final d = await db;
    return {for (final t in backupTables) t: await d.query(t)};
  }

  Future<void> restoreAll(Map<String, dynamic> data) async {
    final d = await db;
    await d.transaction((txn) async {
      for (final t in backupTables) {
        final rows = data[t];
        if (rows is! List) continue;
        await txn.delete(t);
        for (final r in rows) {
          await txn.insert(t, Map<String, Object?>.from(r as Map));
        }
      }
    });
  }
}
