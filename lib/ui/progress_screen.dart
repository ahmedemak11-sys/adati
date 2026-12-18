import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../data/settings.dart';
import '../models/prayer.dart';
import '../services/app_events.dart';
import '../services/progress.dart';
import 'theme.dart';

/// تبويب "تقدمي": السلاسل والتقويم والإحصائيات.
class ProgressScreen extends StatefulWidget {
  const ProgressScreen({super.key, required this.settings});
  final AppSettings settings;

  @override
  State<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends State<ProgressScreen> {
  List<DaySummary> _days = [];

  @override
  void initState() {
    super.initState();
    AppEvents.dataVersion.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    AppEvents.dataVersion.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final d = await ProgressService(widget.settings)
        .range(today.subtract(const Duration(days: 69)), today);
    if (mounted) setState(() => _days = d);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (_days.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('تقدمي')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    final prayerStreak = ProgressService.streak(_days, (d) => d.prayersOnTime == 5);
    final azkarStreak =
        ProgressService.streak(_days, (d) => d.morningComplete && d.eveningComplete);
    final quranStreak = ProgressService.streak(_days, (d) => d.quranComplete);
    final fullStreak = ProgressService.streak(_days, (d) => d.ratio >= 0.8);

    final week = _days.sublist(_days.length - 7);
    final lastWeek = _days.sublist(_days.length - 14, _days.length - 7);
    int onTime(List<DaySummary> l) => l.fold(0, (a, d) => a + d.prayersOnTime);
    int prayed(List<DaySummary> l) => l.fold(0, (a, d) => a + d.prayersPrayed);
    int pages(List<DaySummary> l) => l.fold(0, (a, d) => a + d.quranPages);
    int azkar(List<DaySummary> l) =>
        l.fold(0, (a, d) => a + (d.morningComplete ? 1 : 0) + (d.eveningComplete ? 1 : 0));
    double avg(List<DaySummary> l) => l.fold(0.0, (a, d) => a + d.ratio) / l.length;

    final thisAvg = avg(week), lastAvg = avg(lastWeek);
    final message = thisAvg >= 0.9
        ? 'أسبوع ممتاز، ربنا يثبتك ويتقبل منك 🤍'
        : thisAvg > lastAvg + 0.05
            ? 'أحسن من الأسبوع اللي فات، كمّل كده 💪'
            : thisAvg < lastAvg - 0.05
                ? 'الأسبوع ده أقل شوية، ابدأ من النهارده تاني وربنا يعينك'
                : 'ثابت على التزامك، خطوة صغيرة كل يوم بتفرق';

    // أكتر صلاة بتتأخر فيها الأسبوع ده.
    final lateCount = {for (final p in Prayer.values) p: 0};
    for (final d in week) {
      for (final e in d.prayers.entries) {
        if (e.value != PrayerStatus.onTime) lateCount[e.key] = lateCount[e.key]! + 1;
      }
    }
    final worst = lateCount.entries.reduce((a, b) => b.value > a.value ? b : a);

    return Scaffold(
      appBar: AppBar(title: const Text('تقدمي')),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          children: [
            GradientCard(
              gradient: AppColors.goldGradient,
              child: Row(
                children: [
                  const Icon(Icons.local_fire_department_rounded, color: Colors.white, size: 48),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${arNum(prayerStreak)} يوم',
                            style: const TextStyle(
                                color: Colors.white, fontSize: 30, fontWeight: FontWeight.w800)),
                        const Text('متتالي بتصلي الخمس في وقتها',
                            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                _StreakCard(
                    icon: Icons.auto_awesome_rounded,
                    color: const Color(0xFF7C5CFA),
                    value: azkarStreak,
                    label: 'أذكار الصباح والمساء'),
                const SizedBox(width: 10),
                _StreakCard(
                    icon: Icons.menu_book_rounded,
                    color: AppColors.emerald,
                    value: quranStreak,
                    label: 'ورد القرآن'),
                const SizedBox(width: 10),
                _StreakCard(
                    icon: Icons.verified_rounded,
                    color: const Color(0xFFF08C2E),
                    value: fullStreak,
                    label: 'أيام ٨٠٪ أو أكتر'),
              ],
            ),
            SectionHeader('الأسبوع ده'),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(message,
                        style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 14),
                    _WeekCompare(
                        label: 'صلوات في وقتها',
                        value: onTime(week),
                        last: onTime(lastWeek),
                        max: 35,
                        color: AppColors.onTime),
                    _WeekCompare(
                        label: 'صلوات اتصلت',
                        value: prayed(week),
                        last: prayed(lastWeek),
                        max: 35,
                        color: AppColors.qada),
                    _WeekCompare(
                        label: 'جلسات أذكار',
                        value: azkar(week),
                        last: azkar(lastWeek),
                        max: 14,
                        color: const Color(0xFF7C5CFA)),
                    _WeekCompare(
                        label: 'صفحات قرآن',
                        value: pages(week),
                        last: pages(lastWeek),
                        max: widget.settings.quranDailyPages * 7,
                        color: AppColors.emerald),
                    if (worst.value > 0) ...[
                      const Divider(height: 24),
                      Row(children: [
                        const Icon(Icons.lightbulb_outline_rounded, color: AppColors.gold),
                        const SizedBox(width: 8),
                        Expanded(
                            child: Text(
                                '${worst.key.arabicName} أكتر صلاة اتأخرت فيها الأسبوع ده (${arNum(worst.value)} مرات).')),
                      ]),
                    ],
                  ],
                ),
              ),
            ),
            SectionHeader('آخر ١٠ أسابيع'),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: _Heatmap(days: _days),
              ),
            ),
            SectionHeader('آخر ٧ أيام'),
            for (final d in week.reversed) _DayRow(summary: d),
          ],
        ),
      ),
    );
  }
}

class _StreakCard extends StatelessWidget {
  const _StreakCard(
      {required this.icon, required this.color, required this.value, required this.label});
  final IconData icon;
  final Color color;
  final int value;
  final String label;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                IconBadge(icon, color: color, size: 36),
                const SizedBox(height: 10),
                Text('${arNum(value)} يوم',
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                SizedBox(
                  height: 32,
                  child: Text(label,
                    maxLines: 2,
                    style: TextStyle(
                        fontSize: 11.5,
                        color: Theme.of(context).colorScheme.onSurfaceVariant)),
                ),
              ],
            ),
          ),
        ),
      );
}

class _WeekCompare extends StatelessWidget {
  const _WeekCompare(
      {required this.label,
      required this.value,
      required this.last,
      required this.max,
      required this.color});
  final String label;
  final int value, last, max;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final diff = value - last;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(label, style: const TextStyle(fontWeight: FontWeight.w600))),
              Text('${arNum(value)} / ${arNum(max)}',
                  style: const TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(width: 8),
              if (diff != 0) ...[
                Icon(diff > 0 ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded,
                    size: 14, color: diff > 0 ? AppColors.onTime : AppColors.missed),
                Text(
                  arNum(diff.abs()),
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: diff > 0 ? AppColors.onTime : AppColors.missed),
                ),
              ],
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: max == 0 ? 0 : (value / max).clamp(0, 1),
              minHeight: 8,
              color: color,
              backgroundColor: color.withValues(alpha: 0.12),
            ),
          ),
        ],
      ),
    );
  }
}

class _Heatmap extends StatelessWidget {
  const _Heatmap({required this.days});
  final List<DaySummary> days;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // أعمدة = أسابيع، صفوف = أيام الأسبوع (السبت فوق).
    final weeks = <List<DaySummary?>>[];
    var current = <DaySummary?>[];
    final firstDate = DateTime.parse(days.first.day);
    final lead = (firstDate.weekday + 1) % 7;
    for (var i = 0; i < lead; i++) {
      current.add(null);
    }
    for (final d in days) {
      current.add(d);
      if (current.length == 7) {
        weeks.add(current);
        current = [];
      }
    }
    if (current.isNotEmpty) weeks.add(current);
    final shown = weeks.length > 10 ? weeks.sublist(weeks.length - 10) : weeks;
    Color colorFor(double r) {
      if (r <= 0) return theme.colorScheme.outlineVariant.withValues(alpha: 0.3);
      return Color.lerp(AppColors.emerald.withValues(alpha: 0.2), AppColors.emerald, r)!;
    }

    return Column(
      children: [
        Row(
          children: [
            for (final w in shown)
              Expanded(
                child: Column(
                  children: [
                    for (var r = 0; r < 7; r++)
                      AspectRatio(
                        aspectRatio: 1,
                        child: Container(
                          margin: const EdgeInsets.all(2),
                          decoration: BoxDecoration(
                            color: r < w.length && w[r] != null
                                ? colorFor(w[r]!.ratio)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(5),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text('أقل', style: theme.textTheme.bodySmall),
            for (final r in [0.0, 0.25, 0.5, 0.75, 1.0])
              Container(
                width: 14,
                height: 14,
                margin: const EdgeInsets.symmetric(horizontal: 2),
                decoration:
                    BoxDecoration(color: colorFor(r), borderRadius: BorderRadius.circular(4)),
              ),
            Text('أكتر', style: theme.textTheme.bodySmall),
          ],
        ),
      ],
    );
  }
}

class _DayRow extends StatelessWidget {
  const _DayRow({required this.summary});
  final DaySummary summary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final date = DateTime.parse(summary.day);
    Widget dot(bool ok, IconData icon) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3),
          child: Icon(icon,
              size: 18,
              color: ok ? AppColors.onTime : theme.colorScheme.outlineVariant),
        );
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            SizedBox(
              width: 74,
              child: Text(DateFormat('EEEE', 'ar').format(date),
                  style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
            Text('${arNum(summary.prayersPrayed)}/٥',
                style: TextStyle(color: theme.colorScheme.onSurfaceVariant)),
            const SizedBox(width: 6),
            dot(summary.morningComplete, Icons.wb_sunny_rounded),
            dot(summary.eveningComplete, Icons.nights_stay_rounded),
            dot(summary.quranComplete, Icons.menu_book_rounded),
            const Spacer(),
            ProgressRing(
              value: summary.ratio,
              size: 36,
              stroke: 4,
              child: Text(arNum((summary.ratio * 100).round()),
                  style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800)),
            ),
          ],
        ),
      ),
    );
  }
}
