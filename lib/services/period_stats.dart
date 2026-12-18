import '../models/entities.dart';
import '../models/prayer.dart';
import 'progress.dart';

enum Period { day, week, month }

/// بداية ونهاية فترة فيها [anchor]. الأسبوع بيبدأ السبت زي التقويم المصري.
(DateTime, DateTime) periodRange(Period p, DateTime anchor) {
  final d = DateTime(anchor.year, anchor.month, anchor.day);
  switch (p) {
    case Period.day:
      return (d, d);
    case Period.week:
      final back = (d.weekday + 1) % 7; // السبت = 0
      final start = DateTime(d.year, d.month, d.day - back);
      return (start, DateTime(start.year, start.month, start.day + 6));
    case Period.month:
      return (DateTime(d.year, d.month, 1), DateTime(d.year, d.month + 1, 0));
  }
}

/// نفس الفترة اللي قبلها (امبارح، الأسبوع اللي فات، الشهر اللي فات).
DateTime previousAnchor(Period p, DateTime anchor) => switch (p) {
      Period.day => DateTime(anchor.year, anchor.month, anchor.day - 1),
      Period.week => DateTime(anchor.year, anchor.month, anchor.day - 7),
      Period.month => DateTime(anchor.year, anchor.month - 1, 1),
    };

DateTime nextAnchor(Period p, DateTime anchor) => switch (p) {
      Period.day => DateTime(anchor.year, anchor.month, anchor.day + 1),
      Period.week => DateTime(anchor.year, anchor.month, anchor.day + 7),
      Period.month => DateTime(anchor.year, anchor.month + 1, 1),
    };

/// إنجاز عبادة واحدة في فترة: اتعملت كام مرة من كام.
class Metric {
  const Metric(this.done, this.total);
  final int done, total;
  double get ratio => total == 0 ? 0 : (done / total).clamp(0, 1).toDouble();
}

/// إحصائيات فترة كاملة محسوبة من ملخصات الأيام (لحد النهارده بس).
class PeriodStats {
  PeriodStats(this.days);

  /// الأيام اللي عدّت من الفترة (الأيام الجاية مش محسوبة).
  final List<DaySummary> days;

  int get length => days.length;
  bool get isEmpty => days.isEmpty;

  double get score =>
      isEmpty ? 0 : days.fold(0.0, (a, d) => a + d.ratio) / days.length;

  int countStatus(PrayerStatus s) =>
      days.fold(0, (a, d) => a + d.prayers.values.where((v) => v == s).length);

  int get prayersTotal => length * 5;
  int get prayersLogged => days.fold(0, (a, d) => a + d.prayers.length);
  Metric get prayersOnTime => Metric(countStatus(PrayerStatus.onTime), prayersTotal);
  Metric get prayersPrayed =>
      Metric(days.fold(0, (a, d) => a + d.prayersPrayed), prayersTotal);

  /// كام مرة صليت كل صلاة في وقتها.
  Map<Prayer, int> onTimeByPrayer() => {
        for (final p in Prayer.values)
          p: days.where((d) => d.prayers[p] == PrayerStatus.onTime).length,
      };

  Metric _days(bool Function(DaySummary) ok) =>
      Metric(days.where(ok).length, length);

  Metric get morning => _days((d) => d.morningComplete);
  Metric get evening => _days((d) => d.eveningComplete);
  Metric get wird => _days((d) => d.wirdTotal > 0 && d.wirdComplete);
  bool get hasWird => days.any((d) => d.wirdTotal > 0);
  Metric get quranDays => _days((d) => d.quranComplete);
  Metric get quranPages => Metric(days.fold(0, (a, d) => a + d.quranPages),
      days.fold(0, (a, d) => a + d.quranTarget));

  /// كل عادة: اتعملت كام يوم من الأيام اللي كانت مطلوبة فيها.
  Map<Habit, Metric> habits() {
    final byId = <int, Habit>{};
    final done = <int, int>{}, due = <int, int>{};
    for (final d in days) {
      for (final h in d.habitsDue) {
        byId[h.id!] = h;
        due[h.id!] = (due[h.id!] ?? 0) + 1;
        if (d.habitDone(h)) done[h.id!] = (done[h.id!] ?? 0) + 1;
      }
    }
    return {
      for (final e in byId.entries) e.value: Metric(done[e.key] ?? 0, due[e.key]!),
    };
  }
}
