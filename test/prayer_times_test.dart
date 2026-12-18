import 'package:adati/models/prayer.dart';
import 'package:adati/services/prayer_times.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // القاهرة، 18 ديسمبر 2026 (توقيت مصر UTC+2 في الشتا).
  final service = PrayerTimesService(30.0444, 31.2357);
  final windows = service.windowsFor(DateTime(2026, 12, 18));

  String cairo(DateTime t) {
    final c = t.toUtc().add(const Duration(hours: 2));
    return '${c.hour.toString().padLeft(2, '0')}:${c.minute.toString().padLeft(2, '0')}';
  }

  test('five prayers in order, each window non-empty', () {
    expect(windows.map((w) => w.prayer), Prayer.values);
    for (final w in windows) {
      expect(w.end.isAfter(w.start), isTrue, reason: w.prayer.name);
    }
    for (var i = 1; i < windows.length; i++) {
      expect(windows[i].start.isAfter(windows[i - 1].start), isTrue);
    }
  });

  test('Cairo times are close to the published Egyptian timetable', () {
    final times = {for (final w in windows) w.prayer: cairo(w.start)};
    // print للمراجعة اليدوية
    // ignore: avoid_print
    print(times);
    int minutes(String hm) => int.parse(hm.substring(0, 2)) * 60 + int.parse(hm.substring(3));
    void near(Prayer p, String expected) => expect(
        (minutes(times[p]!) - minutes(expected)).abs() <= 3, isTrue,
        reason: '${p.name}: ${times[p]} vs $expected');
    near(Prayer.fajr, '05:13');
    near(Prayer.dhuhr, '11:55');
    near(Prayer.asr, '14:41');
    near(Prayer.maghrib, '17:00');
    near(Prayer.isha, '18:22');
  });

  test('isha ends at the middle of the night, before next fajr', () {
    final isha = windows.last;
    final nextFajr = service.windowsFor(DateTime(2026, 12, 19)).first.start;
    expect(isha.end.isBefore(nextFajr), isTrue);
    expect(isha.end.isAfter(isha.start), isTrue);
  });

  test('nextPrayer after isha is tomorrow fajr', () {
    final late = windows.last.start.add(const Duration(minutes: 1));
    expect(service.nextPrayer(late).prayer, Prayer.fajr);
  });
}
