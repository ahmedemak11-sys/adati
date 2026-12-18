import 'dart:ui';

import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../data/database.dart';
import 'app_events.dart';
import 'progress.dart';
import '../data/settings.dart';
import '../models/prayer.dart';
import 'prayer_times.dart';

const _prayedAction = 'prayed';
const _daysAhead = 14;

/// رقم ثابت لكل تنبيه: yyyyMMdd * 10 + خانة (0-4 أذان، 5-9 تذكير).
int _id(DateTime day, Prayer p, {required bool reminder}) =>
    (day.year * 10000 + day.month * 100 + day.day) * 10 +
    p.index +
    (reminder ? 5 : 0);

/// تنبيهات غير الصلاة: 1000000000 + yymmdd * 100 + خانة.
int _otherId(DateTime day, int slot) =>
    1000000000 + ((day.year % 100) * 10000 + day.month * 100 + day.day) * 100 + slot;

const _slotMorning = 0, _slotEvening = 1, _slotQuran = 2, _slotWird = 3, _slotSummary = 4;
const _otherDaysAhead = 7;

DateTime _parseDay(String key) => DateTime.parse(key);

/// لما يضغط "صليت" من التنبيه والتطبيق مقفول.
@pragma('vm:entry-point')
Future<void> onBackgroundNotificationResponse(NotificationResponse r) async {
  WidgetsFlutterBinding.ensureInitialized();
  DartPluginRegistrant.ensureInitialized();
  await NotificationService.handleResponse(r);
}

class NotificationService {
  NotificationService._();
  static final plugin = FlutterLocalNotificationsPlugin();

  /// بيتنادى لما الصلاة تتسجل من التنبيه (عشان الشاشة تتحدث).
  static VoidCallback? onPrayerLogged;

  static Future<void> init() async {
    tzdata.initializeTimeZones();
    try {
      final info = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(info.identifier));
    } catch (_) {
      tz.setLocalLocation(tz.getLocation('Africa/Cairo'));
    }
    await plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
      onDidReceiveNotificationResponse: (r) async {
        await handleResponse(r);
        openFromPayload(r.payload);
        onPrayerLogged?.call();
        AppEvents.changed();
      },
      onDidReceiveBackgroundNotificationResponse:
          onBackgroundNotificationResponse,
    );
  }

  /// لو التطبيق اتفتح من تنبيه وهو مقفول خالص.
  static Future<void> handleLaunch() async {
    final details = await plugin.getNotificationAppLaunchDetails();
    final r = details?.notificationResponse;
    if (details?.didNotificationLaunchApp == true && r != null) {
      await handleResponse(r);
      openFromPayload(r.payload);
    }
  }

  /// payload على شكل tab:2:morning يفتح تبويب الأذكار على الصباح.
  static void openFromPayload(String? payload) {
    if (payload == null) return;
    if (payload.startsWith('tab:')) {
      final parts = payload.split(':');
      AppEvents.tab.value = int.tryParse(parts[1]) ?? 0;
      if (parts.length > 2) AppEvents.azkarCategory.value = parts[2];
    } else if (payload.contains('|')) {
      AppEvents.tab.value = 0;
    }
  }

  static Future<void> handleResponse(NotificationResponse r) async {
    if (r.actionId != _prayedAction || r.payload == null) return;
    final parts = r.payload!.split('|');
    final day = parts[0];
    final prayer = Prayer.values.byName(parts[1]);
    await AppDatabase.instance.setPrayerStatus(day, prayer, PrayerStatus.onTime);
    await plugin.cancel(id: _id(_parseDay(day), prayer, reminder: true));
  }

  static Future<void> requestPermissions() async {
    final android = plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    await android?.requestNotificationsPermission();
    await android?.requestExactAlarmsPermission();
  }

  /// يلغي التذكير بتاع صلاة اتسجلت.
  static Future<void> cancelReminder(String day, Prayer p) =>
      plugin.cancel(id: _id(_parseDay(day), p, reminder: true));

  static const _adhanDetails = NotificationDetails(
    android: AndroidNotificationDetails(
      'adhan',
      'دخول وقت الصلاة',
      channelDescription: 'تنبيه عند دخول وقت كل صلاة',
      importance: Importance.high,
      priority: Priority.high,
      category: AndroidNotificationCategory.reminder,
      actions: [
        AndroidNotificationAction(_prayedAction, 'صليت ✓'),
      ],
    ),
  );

  static const _reminderDetails = NotificationDetails(
    android: AndroidNotificationDetails(
      'prayer_reminder',
      'تذكير قبل خروج الوقت',
      channelDescription: 'لو الصلاة لسه ما اتسجلتش قبل ما وقتها يخلص',
      importance: Importance.high,
      priority: Priority.high,
      category: AndroidNotificationCategory.reminder,
      actions: [
        AndroidNotificationAction(_prayedAction, 'صليت ✓'),
      ],
    ),
  );

  static const _companionDetails = NotificationDetails(
    android: AndroidNotificationDetails(
      'companion',
      'الأذكار والورد والعادات',
      channelDescription: 'تذكير بأذكار الصباح والمساء وورد القرآن والعادات',
      importance: Importance.high,
      priority: Priority.high,
      category: AndroidNotificationCategory.reminder,
    ),
  );

  static const _summaryDetails = NotificationDetails(
    android: AndroidNotificationDetails(
      'summary',
      'ملخص آخر اليوم',
      channelDescription: 'اللي فاضلك من مهام النهارده',
      importance: Importance.defaultImportance,
      priority: Priority.defaultPriority,
      styleInformation: BigTextStyleInformation(''),
    ),
  );

  /// يعيد جدولة تنبيهات الأيام الجاية. بيتنادى عند فتح التطبيق وعند تغيير الإعدادات.
  static Future<void>? _running;
  static bool _pending = false;

  /// بيتنادى كتير (مع كل تسجيل)، فبنخلي جدولة واحدة بس شغالة في نفس الوقت.
  static Future<void> rescheduleAll(AppSettings settings) async {
    if (_running != null) {
      _pending = true;
      return _running;
    }
    _running = () async {
      do {
        _pending = false;
        try {
          await _rescheduleAll(settings);
        } catch (_) {
          // التنبيهات مش لازم توقف التطبيق.
        }
      } while (_pending);
    }();
    try {
      await _running;
    } finally {
      _running = null;
    }
  }

  static Future<void> _rescheduleAll(AppSettings settings) async {
    await plugin.cancelAllPendingNotifications();
    final android = plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    final exact = await android?.canScheduleExactNotifications() ?? false;
    final mode = exact
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;

    final times = PrayerTimesService(settings.latitude, settings.longitude);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    for (var i = 0; i < _daysAhead; i++) {
      final day = today.add(Duration(days: i));
      final key = dayKey(day);
      final logged = await AppDatabase.instance.statusesForDay(key);
      for (final w in times.windowsFor(day)) {
        final payload = '$key|${w.prayer.name}';
        if (settings.adhanEnabled && w.start.isAfter(now)) {
          await plugin.zonedSchedule(
            id: _id(day, w.prayer, reminder: false),
            title: 'حان الآن موعد صلاة ${w.prayer.arabicName}',
            body: 'اضغط "صليت" بعد ما تصلي عشان تتسجل',
            scheduledDate: tz.TZDateTime.from(w.start, tz.local),
            notificationDetails: _adhanDetails,
            androidScheduleMode: mode,
            payload: payload,
          );
        }
        final remindAt =
            w.end.subtract(Duration(minutes: settings.reminderMinutes));
        if (settings.reminderEnabled &&
            !logged.containsKey(w.prayer) &&
            remindAt.isAfter(now) &&
            remindAt.isAfter(w.start)) {
          await plugin.zonedSchedule(
            id: _id(day, w.prayer, reminder: true),
            title: 'لسه ما صليتش ${w.prayer.arabicName}؟',
            body: 'فاضل ${settings.reminderMinutes} دقيقة على خروج الوقت',
            scheduledDate: tz.TZDateTime.from(remindAt, tz.local),
            notificationDetails: _reminderDetails,
            androidScheduleMode: mode,
            payload: payload,
          );
        }
      }
    }
    await _scheduleCompanion(settings, times, today, now, mode);
  }

  static Future<void> _at(int id, DateTime when, DateTime now, String title,
      String body, NotificationDetails details, String payload,
      AndroidScheduleMode mode) async {
    if (!when.isAfter(now)) return;
    await plugin.zonedSchedule(
      id: id,
      title: title,
      body: body,
      scheduledDate: tz.TZDateTime.from(when, tz.local),
      notificationDetails: details,
      androidScheduleMode: mode,
      payload: payload,
    );
  }

  static DateTime? _timeOn(DateTime day, String? hhmm) {
    final t = AppSettings.parseTime(hhmm);
    if (t == null) return null;
    return DateTime(day.year, day.month, day.day, t.$1, t.$2);
  }

  /// تنبيهات الأذكار والقرآن والورد والعادات وملخص آخر اليوم.
  static Future<void> _scheduleCompanion(AppSettings settings,
      PrayerTimesService times, DateTime today, DateTime now,
      AndroidScheduleMode mode) async {
    final progress = ProgressService(settings);
    final todaySummary = await progress.summary(today);
    final habits = await AppDatabase.instance.habits();

    for (var i = 0; i < _otherDaysAhead; i++) {
      final day = today.add(Duration(days: i));
      final isToday = i == 0;
      final w = times.windowsFor(day);

      if (settings.morningAzkarEnabled &&
          !(isToday && todaySummary.morningComplete)) {
        await _at(
            _otherId(day, _slotMorning),
            w[0].start.add(Duration(minutes: settings.morningAzkarOffset)),
            now,
            'أذكار الصباح ☀️',
            'ابدأ يومك بذكر الله، دقايق وتكون خلصت',
            _companionDetails,
            'tab:2:morning',
            mode);
      }
      if (settings.eveningAzkarEnabled &&
          !(isToday && todaySummary.eveningComplete)) {
        await _at(
            _otherId(day, _slotEvening),
            w[2].start.add(Duration(minutes: settings.eveningAzkarOffset)),
            now,
            'أذكار المساء 🌙',
            'وقت أذكار المساء، حصّن نفسك',
            _companionDetails,
            'tab:2:evening',
            mode);
      }
      final quranAt = _timeOn(day, settings.quranReminder);
      if (quranAt != null && !(isToday && todaySummary.quranComplete)) {
        await _at(
            _otherId(day, _slotQuran),
            quranAt,
            now,
            'وردك من القرآن 📖',
            isToday && todaySummary.quranPages > 0
                ? 'فاضلك ${todaySummary.quranTarget - todaySummary.quranPages} صفحة من هدف النهارده'
                : 'هدفك النهارده ${settings.quranDailyPages} صفحة، وارجع علّم إنك قريت',
            _companionDetails,
            'tab:3',
            mode);
      }
      final wirdAt = _timeOn(day, settings.wirdReminder);
      if (wirdAt != null &&
          todaySummary.wirdTotal > 0 &&
          !(isToday && todaySummary.wirdComplete)) {
        await _at(
            _otherId(day, _slotWird),
            wirdAt,
            now,
            'وردك اليومي 📿',
            'استغفار وتسبيح وصلاة على النبي ﷺ',
            _companionDetails,
            'tab:2:personal',
            mode);
      }
      for (final h in habits) {
        if (h.id == null || !h.isDueOn(day)) continue;
        final at = _timeOn(day, h.reminder);
        if (at == null) continue;
        if (isToday && todaySummary.habitDone(h)) continue;
        await _at(_otherId(day, 10 + (h.id! % 90)), at, now, h.name,
            'متنساش عادتك النهارده ✨', _companionDetails, 'tab:0', mode);
      }
      final summaryAt = _timeOn(day, settings.summaryTime);
      if (summaryAt != null) {
        final pending = isToday ? todaySummary.pendingLabels() : <String>[];
        if (!isToday || pending.isNotEmpty) {
          await _at(
              _otherId(day, _slotSummary),
              summaryAt,
              now,
              isToday ? 'فاضلك ${pending.length} حاجة النهارده' : 'ملخص يومك',
              isToday
                  ? pending.join('، ')
                  : 'شوف إنجازك النهارده واللي فاضلك قبل ما اليوم يخلص',
              _summaryDetails,
              'tab:0',
              mode);
        }
      }
    }
  }
}
