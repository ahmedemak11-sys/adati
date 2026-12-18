import '../data/database.dart';
import '../data/settings.dart';
import '../models/entities.dart';
import '../models/prayer.dart';

/// ملخص يوم واحد: كل مهمة اتعملت ولا لأ.
class DaySummary {
  DaySummary({
    required this.day,
    required this.prayers,
    required this.morningDone,
    required this.morningTotal,
    required this.eveningDone,
    required this.eveningTotal,
    required this.wirdDone,
    required this.wirdTotal,
    required this.quranPages,
    required this.quranTarget,
    required this.habitsDue,
    required this.habitValues,
  });

  final String day;
  final Map<Prayer, PrayerStatus> prayers;
  final int morningDone, morningTotal;
  final int eveningDone, eveningTotal;
  final int wirdDone, wirdTotal;
  final int quranPages, quranTarget;
  final List<Habit> habitsDue;
  final Map<int, int> habitValues;

  int get prayersPrayed => prayers.values.where((s) => s.isPrayed).length;
  int get prayersOnTime =>
      prayers.values.where((s) => s == PrayerStatus.onTime).length;
  bool get morningComplete => morningTotal > 0 && morningDone >= morningTotal;
  bool get eveningComplete => eveningTotal > 0 && eveningDone >= eveningTotal;
  bool get wirdComplete => wirdTotal == 0 || wirdDone >= wirdTotal;
  bool get quranComplete => quranTarget > 0 && quranPages >= quranTarget;
  bool habitDone(Habit h) => (habitValues[h.id] ?? 0) >= h.target;

  /// عدد المهام الكلي والمكتمل في اليوم (الصلوات الخمس كل واحدة مهمة).
  int get totalTasks => 5 + 2 + 1 + (wirdTotal > 0 ? 1 : 0) + habitsDue.length;
  int get doneTasks =>
      prayersPrayed +
      (morningComplete ? 1 : 0) +
      (eveningComplete ? 1 : 0) +
      (quranComplete ? 1 : 0) +
      (wirdTotal > 0 && wirdComplete ? 1 : 0) +
      habitsDue.where(habitDone).length;
  double get ratio => totalTasks == 0 ? 0 : doneTasks / totalTasks;

  /// المهام اللي لسه ما خلصتش، بالعربي، لملخص آخر اليوم.
  List<String> pendingLabels() => [
        if (prayersPrayed < 5) '${5 - prayersPrayed} صلاة لسه ما اتسجلتش',
        if (!morningComplete) 'أذكار الصباح',
        if (!eveningComplete) 'أذكار المساء',
        if (!quranComplete) 'ورد القرآن (${quranTarget - quranPages} صفحة)',
        if (wirdTotal > 0 && !wirdComplete) 'وردك اليومي',
        for (final h in habitsDue)
          if (!habitDone(h)) h.name,
      ];
}

class ProgressService {
  ProgressService(this.settings);
  final AppSettings settings;
  final _db = AppDatabase.instance;

  /// عدد الأذكار المكتملة في فئة: ذكر يتحسب لما عدّه يوصل للمطلوب.
  Future<(int, int)> _azkarProgress(AzkarCategory c, Map<int, int> done) async {
    final list = await _db.azkar(c);
    final completed = list.where((z) => (done[z.id] ?? 0) >= z.count).length;
    return (completed, list.length);
  }

  Future<DaySummary> summary(DateTime date) async {
    final day = dayKey(date);
    final done = await _db.azkarDone(day);
    final m = await _azkarProgress(AzkarCategory.morning, done);
    final e = await _azkarProgress(AzkarCategory.evening, done);
    final w = await _azkarProgress(AzkarCategory.personal, done);
    final q = await _db.quranFor(day);
    final habits = (await _db.habits()).where((h) => h.isDueOn(date)).toList();
    return DaySummary(
      day: day,
      prayers: await _db.statusesForDay(day),
      morningDone: m.$1,
      morningTotal: m.$2,
      eveningDone: e.$1,
      eveningTotal: e.$2,
      wirdDone: w.$1,
      wirdTotal: w.$2,
      quranPages: q?.pages ?? 0,
      quranTarget: settings.quranDailyPages,
      habitsDue: habits,
      habitValues: await _db.habitValues(day),
    );
  }

  /// ملخصات كل يوم من [from] لـ [to] (شاملين). أسرع من summary يوم بيوم.
  Future<List<DaySummary>> range(DateTime from, DateTime to) async {
    final f = dayKey(from), t = dayKey(to);
    final prayers = await _db.statusesBetween(f, t);
    final quran = {for (final q in await _db.quranBetween(f, t)) q.day: q};
    final habitVals = await _db.habitValuesBetween(f, t);
    final habits = await _db.habits();
    final morning = await _db.azkar(AzkarCategory.morning);
    final evening = await _db.azkar(AzkarCategory.evening);
    final personal = await _db.azkar(AzkarCategory.personal);
    final azkarDone = await _db.azkarDoneBetween(f, t);

    final out = <DaySummary>[];
    for (var d = DateTime(from.year, from.month, from.day);
        !d.isAfter(to);
        d = DateTime(d.year, d.month, d.day + 1)) {
      final key = dayKey(d);
      final done = azkarDone[key] ?? const <int, int>{};
      int count(List<Zikr> l) => l.where((z) => (done[z.id] ?? 0) >= z.count).length;
      out.add(DaySummary(
        day: key,
        prayers: prayers[key] ?? {},
        morningDone: count(morning),
        morningTotal: morning.length,
        eveningDone: count(evening),
        eveningTotal: evening.length,
        wirdDone: count(personal),
        wirdTotal: personal.length,
        quranPages: quran[key]?.pages ?? 0,
        quranTarget: settings.quranDailyPages,
        habitsDue: habits.where((h) => h.isDueOn(d)).toList(),
        habitValues: habitVals[key] ?? {},
      ));
    }
    return out;
  }

  /// عدد الأيام المتتالية اللي الشرط اتحقق فيها، لحد النهارده.
  /// لو النهارده لسه ما اتحققش، بنعد من امبارح (اليوم لسه ما خلصش).
  static int streak(List<DaySummary> daysOldestFirst, bool Function(DaySummary) ok) {
    var i = daysOldestFirst.length - 1;
    if (i >= 0 && !ok(daysOldestFirst[i])) i--;
    var n = 0;
    while (i >= 0 && ok(daysOldestFirst[i])) {
      n++;
      i--;
    }
    return n;
  }
}
