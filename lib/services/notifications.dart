import 'dart:ui';

import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../data/database.dart';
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
        onPrayerLogged?.call();
      },
      onDidReceiveBackgroundNotificationResponse:
          onBackgroundNotificationResponse,
    );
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

  /// يعيد جدولة تنبيهات الأيام الجاية. بيتنادى عند فتح التطبيق وعند تغيير الإعدادات.
  static Future<void> rescheduleAll(AppSettings settings) async {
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
  }
}
