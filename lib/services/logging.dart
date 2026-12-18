import '../data/database.dart';
import '../data/settings.dart';
import '../models/entities.dart';
import 'app_events.dart';
import 'notifications.dart';

/// تسجيل سريع لحاجات اليوم كله مرة واحدة (من غير ما تعدّ ذكر ذكر).
class QuickLog {
  QuickLog._();

  /// علّم كل أذكار فئة إنها خلصت في [day]، أو امسحها لو [complete] = false.
  static Future<void> azkarCategory(
      AppSettings settings, AzkarCategory c, String day, bool complete) async {
    final db = AppDatabase.instance;
    for (final z in await db.azkar(c)) {
      await db.setZikrDone(day, z.id, complete ? z.count : 0);
    }
    _changed(settings);
  }

  static Future<void> habit(
      AppSettings settings, String day, Habit h, int value) async {
    await AppDatabase.instance.setHabitValue(day, h.id!, value);
    _changed(settings);
  }

  static void _changed(AppSettings settings) {
    AppEvents.changed();
    NotificationService.rescheduleAll(settings);
  }
}
