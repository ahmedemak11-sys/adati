import 'package:adhan/adhan.dart' hide Prayer;

import '../models/prayer.dart';

/// وقت صلاة واحدة: بدايته ونهايته (بالتوقيت المحلي).
class PrayerWindow {
  const PrayerWindow(this.prayer, this.start, this.end);
  final Prayer prayer;
  final DateTime start;
  final DateTime end;

  bool contains(DateTime t) => !t.isBefore(start) && t.isBefore(end);
}

/// حساب المواقيت على الجهاز نفسه (من غير نت) بطريقة الهيئة المصرية العامة للمساحة.
class PrayerTimesService {
  PrayerTimesService(double lat, double lng)
      : _coordinates = Coordinates(lat, lng),
        _params = CalculationMethod.egyptian.getParameters()
          ..madhab = Madhab.shafi;

  final Coordinates _coordinates;
  final CalculationParameters _params;

  PrayerTimes _timesFor(DateTime day) => PrayerTimes(
      _coordinates, DateComponents(day.year, day.month, day.day), _params);

  /// أوقات الصلوات الخمس ليوم معين.
  ///
  /// نهاية كل صلاة = دخول اللي بعدها، والفجر ينتهي بالشروق.
  /// العشاء نعتبر نهايتها منتصف الليل (بين المغرب والفجر) عشان التذكير
  /// ما يجيش وإنت نايم.
  List<PrayerWindow> windowsFor(DateTime day) {
    final t = _timesFor(day);
    final next = _timesFor(day.add(const Duration(days: 1)));
    final fajr = t.fajr.toLocal();
    final sunrise = t.sunrise.toLocal();
    final dhuhr = t.dhuhr.toLocal();
    final asr = t.asr.toLocal();
    final maghrib = t.maghrib.toLocal();
    final isha = t.isha.toLocal();
    final nextFajr = next.fajr.toLocal();
    final midnight = maghrib.add(nextFajr.difference(maghrib) ~/ 2);
    return [
      PrayerWindow(Prayer.fajr, fajr, sunrise),
      PrayerWindow(Prayer.dhuhr, dhuhr, asr),
      PrayerWindow(Prayer.asr, asr, maghrib),
      PrayerWindow(Prayer.maghrib, maghrib, isha),
      PrayerWindow(Prayer.isha, isha, midnight),
    ];
  }

  DateTime sunriseFor(DateTime day) => _timesFor(day).sunrise.toLocal();

  /// الصلاة الجاية (ممكن تكون فجر بكرة).
  PrayerWindow nextPrayer(DateTime now) {
    for (final w in windowsFor(now)) {
      if (w.start.isAfter(now)) return w;
    }
    return windowsFor(now.add(const Duration(days: 1))).first;
  }

  /// الصلاة اللي وقتها داخل دلوقتي، لو فيه.
  PrayerWindow? currentPrayer(DateTime now) {
    for (final w in windowsFor(now)) {
      if (w.contains(now)) return w;
    }
    return null;
  }
}
