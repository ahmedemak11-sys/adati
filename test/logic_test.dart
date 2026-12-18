import 'package:adati/data/azkar_data.dart';
import 'package:adati/models/prayer.dart';
import 'package:adati/services/progress.dart';
import 'package:adati/services/quran.dart';
import 'package:flutter_test/flutter_test.dart';

DaySummary day(String key, {int onTime = 0, bool quran = false}) => DaySummary(
      day: key,
      prayers: {for (final p in Prayer.values.take(onTime)) p: PrayerStatus.onTime},
      morningDone: 0,
      morningTotal: 10,
      eveningDone: 0,
      eveningTotal: 10,
      wirdDone: 0,
      wirdTotal: 0,
      quranPages: quran ? 20 : 0,
      quranTarget: 20,
      habitsDue: const [],
      habitValues: const {},
    );

void main() {
  test('juz of page follows the Madina mushaf', () {
    expect(juzOfPage(1), 1);
    expect(juzOfPage(21), 1);
    expect(juzOfPage(22), 2);
    expect(juzOfPage(582), 30);
    expect(juzOfPage(604), 30);
  });

  test('streak counts back from yesterday when today is not done yet', () {
    final days = [
      day('2026-12-14', onTime: 5),
      day('2026-12-15', onTime: 3),
      day('2026-12-16', onTime: 5),
      day('2026-12-17', onTime: 5),
      day('2026-12-18', onTime: 2),
    ];
    expect(ProgressService.streak(days, (d) => d.prayersOnTime == 5), 2);
    days[4] = day('2026-12-18', onTime: 5);
    expect(ProgressService.streak(days, (d) => d.prayersOnTime == 5), 3);
  });

  test('day ratio counts prayers, azkar and quran', () {
    final d = day('2026-12-18', onTime: 5, quran: true);
    expect(d.totalTasks, 8);
    expect(d.doneTasks, 6);
    expect(d.pendingLabels(), ['أذكار الصباح', 'أذكار المساء']);
  });

  test('Hisn al-Muslim seeds are clean and complete', () {
    expect(azkarSeeds.length, greaterThanOrEqualTo(24));
    final keys = <String>{};
    for (final z in [...azkarSeeds, ...personalSeeds]) {
      expect(keys.add(z.key), isTrue, reason: 'duplicate ${z.key}');
      expect(z.count, greaterThan(0));
      expect(z.morning.contains('ـ'), isFalse, reason: 'tatweel in ${z.key}');
      expect(z.source, isNotEmpty, reason: z.key);
      expect(['both', 'morning', 'evening'], contains(z.when));
    }
    final morning = azkarSeeds.where((z) => z.when != 'evening').length;
    final evening = azkarSeeds.where((z) => z.when != 'morning').length;
    expect(morning, 25);
    expect(evening, 22);
  });
}
