// يطلع صور لشاشات التطبيق للمراجعة: flutter test test_screens
import 'dart:io';
import 'dart:ui' as ui;

import 'package:adati/data/database.dart';
import 'package:adati/data/settings.dart';
import 'package:adati/models/entities.dart';
import 'package:adati/models/prayer.dart';
import 'package:adati/services/app_events.dart';
import 'package:adati/ui/habit_detail_screen.dart';
import 'package:adati/ui/home_shell.dart';
import 'package:adati/ui/theme.dart';
import 'package:adati/ui/zikr_session_screen.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<void> _font(String family, List<String> files) async {
  final loader = FontLoader(family);
  for (final f in files) {
    loader.addFont(File(f).readAsBytes().then((b) => ByteData.view(b.buffer)));
  }
  await loader.load();
}

final _key = GlobalKey();

Future<void> _shot(WidgetTester tester, String name) async {
  await tester.pump(const Duration(seconds: 1));
  await tester.runAsync(() async {
    final boundary = _key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 1.5);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final out = File('${Platform.environment['SHOTS'] ?? '/tmp/shots'}/$name.png');
    await out.create(recursive: true);
    await out.writeAsBytes(bytes!.buffer.asUint8List());
  });
}

void main() {
  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    await _font('Tajawal', [
      'assets/fonts/Tajawal-Regular.ttf',
      'assets/fonts/Tajawal-Medium.ttf',
      'assets/fonts/Tajawal-Bold.ttf',
      'assets/fonts/Tajawal-ExtraBold.ttf',
    ]);
    await _font('Amiri', ['assets/fonts/Amiri-Regular.ttf', 'assets/fonts/Amiri-Bold.ttf']);
    await _font('MaterialIcons', [
      '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'
    ]);
    await initializeDateFormatting('ar');
    HijriCalendar.setLocal('ar');
  });

  for (final dark in [false, true]) {
    testWidgets('screens ${dark ? 'dark' : 'light'}', (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 2.75;
      SharedPreferences.setMockInitialValues({
        'lat': 30.0444,
        'lng': 31.2357,
        'locationName': 'القاهرة',
        'quranPosition': 187,
        'khatmas': 1,
        'lastUpdateCheck': DateTime.now().millisecondsSinceEpoch,
      });
      final settings = await AppSettings.load();
      await tester.runAsync(() async {
        final dbPath = '${Directory.systemTemp.path}/adati_shots_$dark.db';
        if (File(dbPath).existsSync()) File(dbPath).deleteSync();
        AppDatabase.instance.overridePath = dbPath;
        await AppDatabase.instance.close();
        final db = AppDatabase.instance;
        final now = DateTime.now();
        for (var i = 1; i <= 20; i++) {
          final d = dayKey(now.subtract(Duration(days: i)));
          for (final p in Prayer.values) {
            final s = (i + p.index) % 7 == 0
                ? PrayerStatus.late
                : (i + p.index) % 11 == 0
                    ? PrayerStatus.qada
                    : PrayerStatus.onTime;
            await db.setPrayerStatus(d, p, s);
          }
          if (i % 3 != 0) await db.setQuran(d, 10 + (i * 7) % 15, 0);
        }
        final today = dayKey(now);
        await db.setPrayerStatus(today, Prayer.fajr, PrayerStatus.onTime);
        await db.setPrayerStatus(today, Prayer.dhuhr, PrayerStatus.late);
        await db.setQuran(today, 8, 187);
        final morning = await db.azkar(AzkarCategory.morning);
        for (final z in morning.take(9)) {
          await db.setZikrDone(today, z.id, z.count);
        }
        await db.setZikrDone(today, morning[9].id, 2);
        await db.saveHabit(Habit(name: 'صدقة يومية', icon: 'charity'));
        await db.saveHabit(Habit(
            name: 'قيام الليل', icon: 'qiyam', kind: HabitKind.count, target: 4, unit: 'ركعات'));
        final hs = await db.habits();
        await db.setHabitValue(today, hs.first.id!, 1);
        await db.setHabitValue(today, hs.last.id!, 2);
        final evening = await db.azkar(AzkarCategory.evening);
        for (var i = 1; i <= 20; i++) {
          final d = dayKey(now.subtract(Duration(days: i)));
          if (i % 4 != 0) await db.setHabitValue(d, hs.first.id!, 1);
          if (i % 3 == 0) await db.setHabitValue(d, hs.last.id!, 4);
          if (i % 5 != 0) {
            for (final z in morning) {
              await db.setZikrDone(d, z.id, z.count);
            }
          }
          if (i % 2 == 0) {
            for (final z in evening) {
              await db.setZikrDone(d, z.id, z.count);
            }
          }
        }
      });

      await tester.pumpWidget(MaterialApp(
        debugShowCheckedModeBanner: false,
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: buildTheme(dark ? Brightness.dark : Brightness.light),
        home: RepaintBoundary(key: _key, child: HomeShell(settings: settings)),
      ));
      final suffix = dark ? '_dark' : '';
      for (var tab = 0; tab < 5; tab++) {
        AppEvents.tab.value = tab;
        for (var i = 0; i < 14; i++) {
          await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 150)));
          await tester.pump(const Duration(milliseconds: 200));
        }
        await _shot(tester, 'tab$tab$suffix');
      }
      // شاشة تقدمي كاملة بالطول: أسبوع، شهر، يوم.
      Future<void> settle([int n = 30]) async {
        for (var i = 0; i < n; i++) {
          await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 150)));
          await tester.pump(const Duration(milliseconds: 200));
        }
      }
      tester.view.physicalSize = const Size(1080, 6200);
      AppEvents.tab.value = 4;
      await settle();
      await _shot(tester, 'progress_week$suffix');
      await tester.tap(find.text('شهر'));
      await settle();
      await _shot(tester, 'progress_month$suffix');
      await tester.tap(find.text('يوم'));
      await settle();
      await _shot(tester, 'progress_day$suffix');
      await tester.tap(find.text('أسبوع'));
      await settle();
      AppEvents.tab.value = 3;
      tester.view.physicalSize = const Size(1080, 3400);
      await settle();
      await _shot(tester, 'quran_full$suffix');
      AppEvents.tab.value = 0;
      await settle();
      await _shot(tester, 'today_full$suffix');
      tester.view.physicalSize = const Size(1080, 2340);
      final habit = (await tester.runAsync(() => AppDatabase.instance.habits()))!.first;
      await tester.pumpWidget(MaterialApp(
        debugShowCheckedModeBanner: false,
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: buildTheme(dark ? Brightness.dark : Brightness.light),
        home: RepaintBoundary(
            key: _key, child: HabitDetailScreen(habit: habit, settings: settings)),
      ));
      await settle(8);
      await _shot(tester, 'habit$suffix');
      // جلسة أذكار.
      await tester.pumpWidget(MaterialApp(
        debugShowCheckedModeBanner: false,
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: buildTheme(dark ? Brightness.dark : Brightness.light),
        home: RepaintBoundary(
            key: _key,
            child: ZikrSessionScreen(
                category: AzkarCategory.morning, settings: settings, startAt: 9)),
      ));
      for (var i = 0; i < 8; i++) {
        await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 150)));
        await tester.pump(const Duration(milliseconds: 200));
      }
      await _shot(tester, 'session$suffix');
      AppEvents.tab.value = 0;
    });
  }
}
