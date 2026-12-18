import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../data/settings.dart';
import '../models/entities.dart';
import '../models/prayer.dart';
import '../services/app_events.dart';
import '../services/logging.dart';
import '../services/period_stats.dart';
import '../services/prayer_times.dart';
import '../services/progress.dart';
import 'habit_detail_screen.dart';
import 'prayer_actions.dart';
import 'quran_log_sheet.dart';
import 'theme.dart';

const _azkarMorningColor = Color(0xFFF08C2E);
const _azkarEveningColor = Color(0xFF5B7CFA);
const _wirdColor = Color(0xFF7C5CFA);

/// تبويب "تقدمي": ماشي إزاي في عباداتك في اليوم أو الأسبوع أو الشهر.
class ProgressScreen extends StatefulWidget {
  const ProgressScreen({super.key, required this.settings});
  final AppSettings settings;

  @override
  State<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends State<ProgressScreen> {
  Period _period = Period.week;
  DateTime _anchor = _todayDate();
  PeriodStats? _cur, _prev;
  List<DaySummary> _history = [];
  List<DaySummary> _fullPeriod = [];

  static DateTime _todayDate() {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  AppSettings get settings => widget.settings;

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

  Future<List<DaySummary>> _rangeUpToToday(DateTime from, DateTime to) async {
    final today = _todayDate();
    if (from.isAfter(today)) return [];
    final end = to.isAfter(today) ? today : to;
    return ProgressService(settings).range(from, end);
  }

  int _loadId = 0;

  Future<void> _load() => _loadData(withHistory: true);

  Future<void> _loadData({bool withHistory = false}) async {
    final id = ++_loadId;
    final svc = ProgressService(settings);
    final today = _todayDate();
    final (from, to) = periodRange(_period, _anchor);
    final (pFrom, pTo) = periodRange(_period, previousAnchor(_period, _anchor));
    final cur = await _rangeUpToToday(from, to);
    final prev = await _rangeUpToToday(pFrom, pTo);
    final history = withHistory || _history.isEmpty
        ? await svc.range(today.subtract(const Duration(days: 365)), today)
        : _history;
    if (!mounted || id != _loadId) return; // فيه تحميل أحدث شغال
    setState(() {
      _cur = PeriodStats(cur);
      _prev = PeriodStats(prev);
      _fullPeriod = cur;
      _history = history;
    });
  }

  void _go(DateTime anchor, [Period? p]) {
    setState(() {
      _anchor = anchor;
      if (p != null) _period = p;
      _cur = null; // ماتعرضش بيانات الفترة القديمة لحد ما الجديدة تحمّل
    });
    _loadData();
  }

  bool get _isCurrent {
    final (from, to) = periodRange(_period, _todayDate());
    return !_anchor.isBefore(from) && !_anchor.isAfter(to);
  }

  String get _periodName => switch (_period) {
    Period.day => 'اليوم',
    Period.week => 'الأسبوع',
    Period.month => 'الشهر',
  };

  String get _title {
    final today = _todayDate();
    final (from, to) = periodRange(_period, _anchor);
    switch (_period) {
      case Period.day:
        if (_anchor == today) return 'النهارده';
        if (_anchor == today.subtract(const Duration(days: 1))) return 'امبارح';
        return DateFormat('EEEE d MMMM', 'ar').format(_anchor);
      case Period.week:
        if (_isCurrent) return 'الأسبوع ده';
        if (previousAnchor(
              Period.week,
              today,
            ).isAfter(from.subtract(const Duration(days: 1))) &&
            !previousAnchor(Period.week, today).isAfter(to)) {
          return 'الأسبوع اللي فات';
        }
        return 'أسبوع ${DateFormat('d MMMM', 'ar').format(from)}';
      case Period.month:
        if (_isCurrent) return 'الشهر ده';
        return DateFormat('MMMM y', 'ar').format(from);
    }
  }

  String get _subtitle {
    final (from, to) = periodRange(_period, _anchor);
    final f = DateFormat('d MMMM', 'ar');
    return switch (_period) {
      Period.day => DateFormat('d MMMM y', 'ar').format(from),
      Period.week => '${f.format(from)} – ${f.format(to)}',
      Period.month => '${arNum(_cur?.length ?? 0)} يوم لحد دلوقتي',
    };
  }

  String get _prevName => switch (_period) {
    Period.day => 'امبارحه',
    Period.week => 'الأسبوع اللي قبله',
    Period.month => 'الشهر اللي قبله',
  };

  @override
  Widget build(BuildContext context) {
    final cur = _cur;
    return Scaffold(
      appBar: AppBar(title: const Text('تقدمي')),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          children: [
            SegmentedButton<Period>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: Period.day, label: Text('يوم')),
                ButtonSegment(value: Period.week, label: Text('أسبوع')),
                ButtonSegment(value: Period.month, label: Text('شهر')),
              ],
              selected: {_period},
              onSelectionChanged: (s) => _go(_todayDate(), s.first),
            ),
            const SizedBox(height: 8),
            _navigator(),
            const SizedBox(height: 8),
            if (cur == null)
              const Padding(
                padding: EdgeInsets.all(48),
                child: Center(child: CircularProgressIndicator()),
              )
            else ...[
              _scoreCard(cur, _prev!),
              if (_period == Period.day && cur.days.isNotEmpty) ...[
                SectionHeader(
                  'سجّل أو عدّل ${_title == 'النهارده' ? 'النهارده' : 'اليوم ده'}',
                ),
                _DayEditor(summary: cur.days.single, settings: settings),
              ] else if (_period != Period.day) ...[
                SectionHeader(
                  _period == Period.week ? 'يوم بيوم' : 'أيام الشهر',
                ),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 16, 12, 12),
                    child: _period == Period.week
                        ? _WeekBars(
                            from: periodRange(_period, _anchor).$1,
                            days: _fullPeriod,
                            onTap: (d) => _go(d, Period.day),
                          )
                        : _MonthGrid(
                            month: periodRange(_period, _anchor).$1,
                            days: _fullPeriod,
                            onTap: (d) => _go(d, Period.day),
                          ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    'اضغط على أي يوم تشوف تفاصيله أو تسجّل حاجة نسيتها',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                SectionHeader(
                  'عباداتك ${_isCurrent ? '$_periodName ده' : 'في الفترة دي'}',
                ),
                _Breakdown(cur: cur, prev: _prev!, settings: settings),
              ],
              SectionHeader('سلاسلك'),
              _streaks(),
            ],
          ],
        ),
      ),
    );
  }

  Widget _navigator() {
    final theme = Theme.of(context);
    return Row(
      children: [
        IconButton(
          tooltip: 'اللي قبله',
          onPressed: () => _go(previousAnchor(_period, _anchor)),
          icon: const Icon(Icons.chevron_left_rounded),
        ),
        Expanded(
          child: Column(
            children: [
              Text(
                _title,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                _subtitle,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: 'اللي بعده',
          onPressed: _isCurrent
              ? null
              : () => _go(nextAnchor(_period, _anchor)),
          icon: const Icon(Icons.chevron_right_rounded),
        ),
      ],
    );
  }

  Widget _scoreCard(PeriodStats cur, PeriodStats prev) {
    const white = Colors.white;
    final score = cur.score;
    final diff = prev.isEmpty ? null : ((score - prev.score) * 100).round();
    final message = cur.isEmpty
        ? 'لسه مفيش أيام في الفترة دي'
        : score >= 0.9
        ? 'ما شاء الله، ربنا يثبتك ويتقبل منك 🤍'
        : diff != null && diff >= 5
        ? 'أحسن من $_prevName، كمّل كده 💪'
        : diff != null && diff <= -5
        ? 'أقل شوية من $_prevName، ابدأ من دلوقتي وربنا يعينك'
        : score >= 0.6
        ? 'ثابت على التزامك، خطوة صغيرة كل يوم بتفرق'
        : 'كل خطوة بتقربك، ابدأ بالصلاة في وقتها';
    return GradientCard(
      child: Row(
        children: [
          ProgressRing(
            value: score,
            size: 96,
            stroke: 10,
            color: AppColors.gold,
            track: white.withValues(alpha: 0.18),
            child: Text(
              '${arNum((score * 100).round())}٪',
              style: const TextStyle(
                color: white,
                fontSize: 22,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _period == Period.day ? 'إنجازك في اليوم ده' : 'متوسط إنجازك',
                  style: TextStyle(color: white.withValues(alpha: 0.8)),
                ),
                const SizedBox(height: 6),
                Text(
                  message,
                  style: const TextStyle(
                    color: white,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    height: 1.4,
                  ),
                ),
                if (diff != null && diff != 0) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: white.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          diff > 0
                              ? Icons.trending_up_rounded
                              : Icons.trending_down_rounded,
                          size: 16,
                          color: diff > 0
                              ? AppColors.gold
                              : const Color(0xFFFFB4B4),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '${diff > 0 ? '+' : '−'}${arNum(diff.abs())}٪ عن $_prevName',
                          style: const TextStyle(
                            color: white,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _streaks() {
    final d = _history;
    if (d.isEmpty) return const SizedBox.shrink();
    int s(bool Function(DaySummary) ok) => ProgressService.streak(d, ok);
    return Column(
      children: [
        Row(
          children: [
            _StreakCard(
              icon: Icons.mosque_rounded,
              color: AppColors.onTime,
              value: s((x) => x.prayersOnTime == 5),
              label: 'الخمس في وقتها',
            ),
            const SizedBox(width: 10),
            _StreakCard(
              icon: Icons.auto_awesome_rounded,
              color: _wirdColor,
              value: s((x) => x.morningComplete && x.eveningComplete),
              label: 'أذكار الصباح والمساء',
            ),
            const SizedBox(width: 10),
            _StreakCard(
              icon: Icons.menu_book_rounded,
              color: AppColors.emerald,
              value: s((x) => x.quranComplete),
              label: 'ورد القرآن',
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'السلسلة = عدد الأيام ورا بعض اللي عملت فيها العبادة كاملة',
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
      ],
    );
  }
}

Color _ratioColor(BuildContext context, double r) {
  if (r <= 0) {
    return Theme.of(context).colorScheme.outlineVariant.withValues(alpha: 0.35);
  }
  return Color.lerp(
    AppColors.emerald.withValues(alpha: 0.25),
    AppColors.emerald,
    r,
  )!;
}

class _WeekBars extends StatelessWidget {
  const _WeekBars({
    required this.from,
    required this.days,
    required this.onTap,
  });
  final DateTime from;
  final List<DaySummary> days;
  final ValueChanged<DateTime> onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final byDay = {for (final d in days) d.day: d};
    final now = DateTime.now();
    return SizedBox(
      height: 170,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < 7; i++)
            Builder(
              builder: (context) {
                final date = DateTime(from.year, from.month, from.day + i);
                final s = byDay[dayKey(date)];
                final isToday = dayKey(date) == dayKey(now);
                final r = s?.ratio ?? 0;
                return Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: s == null ? null : () => onTap(date),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Text(
                          s == null ? '' : '${arNum((r * 100).round())}٪',
                          style: const TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 400),
                          height: s == null ? 6 : 110 * r + 6,
                          margin: const EdgeInsets.symmetric(horizontal: 6),
                          decoration: BoxDecoration(
                            color: s == null
                                ? theme.colorScheme.outlineVariant.withValues(
                                    alpha: 0.25,
                                  )
                                : r >= 0.8
                                ? AppColors.emerald
                                : r >= 0.5
                                ? AppColors.emerald.withValues(alpha: 0.6)
                                : AppColors.late.withValues(alpha: 0.75),
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          DateFormat('E', 'ar').format(date),
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: isToday
                                ? FontWeight.w800
                                : FontWeight.w500,
                            color: isToday
                                ? theme.colorScheme.primary
                                : theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        Text(
                          arNum(date.day),
                          style: TextStyle(
                            fontSize: 10,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}

class _MonthGrid extends StatelessWidget {
  const _MonthGrid({
    required this.month,
    required this.days,
    required this.onTap,
  });
  final DateTime month;
  final List<DaySummary> days;
  final ValueChanged<DateTime> onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final byDay = {for (final d in days) d.day: d};
    final count = DateTime(month.year, month.month + 1, 0).day;
    final lead = (month.weekday + 1) % 7; // السبت أول عمود
    const names = ['س', 'ح', 'ن', 'ث', 'ر', 'خ', 'ج'];
    final cells = <Widget>[
      for (final n in names)
        Center(
          child: Text(
            n,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      for (var i = 0; i < lead; i++) const SizedBox.shrink(),
      for (var d = 1; d <= count; d++)
        Builder(
          builder: (context) {
            final date = DateTime(month.year, month.month, d);
            final s = byDay[dayKey(date)];
            final r = s?.ratio ?? 0;
            final isToday = dayKey(date) == dayKey(DateTime.now());
            return InkWell(
              onTap: s == null ? null : () => onTap(date),
              borderRadius: BorderRadius.circular(10),
              child: Container(
                margin: const EdgeInsets.all(2.5),
                decoration: BoxDecoration(
                  color: s == null
                      ? Colors.transparent
                      : _ratioColor(context, r),
                  borderRadius: BorderRadius.circular(10),
                  border: isToday
                      ? Border.all(color: AppColors.gold, width: 2)
                      : null,
                ),
                child: Center(
                  child: Text(
                    arNum(d),
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: s == null
                          ? theme.colorScheme.onSurfaceVariant.withValues(
                              alpha: 0.4,
                            )
                          : r > 0.55
                          ? Colors.white
                          : theme.colorScheme.onSurface,
                    ),
                  ),
                ),
              ),
            );
          },
        ),
    ];
    return Column(
      children: [
        GridView.count(
          crossAxisCount: 7,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          children: cells,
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
                decoration: BoxDecoration(
                  color: _ratioColor(context, r),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            Text('أكتر', style: theme.textTheme.bodySmall),
          ],
        ),
      ],
    );
  }
}

/// تفاصيل كل عبادة في الفترة مع المقارنة باللي قبلها.
class _Breakdown extends StatelessWidget {
  const _Breakdown({
    required this.cur,
    required this.prev,
    required this.settings,
  });
  final PeriodStats cur, prev;
  final AppSettings settings;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final days = cur.length;
    final prevHabits = {
      for (final e in prev.habits().entries) e.key.id: e.value,
    };

    // أكتر صلاة بتفوت وقتها.
    final byPrayer = cur.onTimeByPrayer();
    final worst = byPrayer.entries.reduce((a, b) => b.value < a.value ? b : a);

    return Column(
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _MetricRow(
                  icon: Icons.mosque_rounded,
                  color: AppColors.onTime,
                  title: 'الصلاة في وقتها',
                  metric: cur.prayersOnTime,
                  prev: prev.isEmpty ? null : prev.prayersOnTime,
                  unit: 'صلاة',
                ),
                const SizedBox(height: 12),
                _StatusBar(stats: cur),
                const SizedBox(height: 14),
                Row(
                  children: [
                    for (final p in Prayer.values)
                      Expanded(
                        child: Column(
                          children: [
                            Text(
                              p.arabicName,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            ProgressRing(
                              value: days == 0 ? 0 : byPrayer[p]! / days,
                              size: 44,
                              stroke: 5,
                              color: AppColors.onTime,
                              child: Text(
                                arNum(byPrayer[p]!),
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'من ${arNum(days)}',
                              style: TextStyle(
                                fontSize: 10.5,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
                if (days > 1 && worst.value < days) ...[
                  const Divider(height: 26),
                  Row(
                    children: [
                      const Icon(
                        Icons.lightbulb_outline_rounded,
                        color: AppColors.gold,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${worst.key.arabicName} أكتر صلاة محتاجة تركيز: صليتها في وقتها ${arNum(worst.value)} من ${arNum(days)} أيام.',
                          style: theme.textTheme.bodyMedium,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                _MetricRow(
                  icon: Icons.wb_sunny_rounded,
                  color: _azkarMorningColor,
                  title: 'أذكار الصباح',
                  metric: cur.morning,
                  prev: prev.isEmpty ? null : prev.morning,
                  unit: 'يوم',
                ),
                const Divider(height: 26),
                _MetricRow(
                  icon: Icons.nights_stay_rounded,
                  color: _azkarEveningColor,
                  title: 'أذكار المساء',
                  metric: cur.evening,
                  prev: prev.isEmpty ? null : prev.evening,
                  unit: 'يوم',
                ),
                if (cur.hasWird) ...[
                  const Divider(height: 26),
                  _MetricRow(
                    icon: Icons.blur_circular_rounded,
                    color: _wirdColor,
                    title: 'وردي اليومي',
                    metric: cur.wird,
                    prev: prev.isEmpty ? null : prev.wird,
                    unit: 'يوم',
                  ),
                ],
                const Divider(height: 26),
                _MetricRow(
                  icon: Icons.menu_book_rounded,
                  color: AppColors.emerald,
                  title: 'ورد القرآن',
                  metric: cur.quranDays,
                  prev: prev.isEmpty ? null : prev.quranDays,
                  unit: 'يوم',
                  extra:
                      'قريت ${arNum(cur.quranPages.done)} صفحة من ${arNum(cur.quranPages.total)}',
                ),
              ],
            ),
          ),
        ),
        if (cur.habits().isNotEmpty) ...[
          const SizedBox(height: 10),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  for (final (i, e) in cur.habits().entries.indexed) ...[
                    if (i > 0) const Divider(height: 26),
                    _MetricRow(
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => HabitDetailScreen(
                            habit: e.key,
                            settings: settings,
                          ),
                        ),
                      ),
                      icon: habitIconFor(e.key.icon).$1,
                      color: habitIconFor(e.key.icon).$2,
                      title: e.key.name,
                      metric: e.value,
                      prev: prevHabits[e.key.id],
                      unit: 'يوم',
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _MetricRow extends StatelessWidget {
  const _MetricRow({
    required this.icon,
    required this.color,
    required this.title,
    required this.metric,
    required this.prev,
    required this.unit,
    this.extra,
    this.onTap,
  });
  final VoidCallback? onTap;
  final IconData icon;
  final Color color;
  final String title, unit;
  final Metric metric;
  final Metric? prev;
  final String? extra;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pct = (metric.ratio * 100).round();
    final diff = prev == null || prev!.total == 0
        ? 0
        : pct - (prev!.ratio * 100).round();
    final row = Row(
      children: [
        IconBadge(icon, color: color, size: 40),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                      ),
                    ),
                  ),
                  Text(
                    '${arNum(pct)}٪',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: color,
                      fontSize: 15,
                    ),
                  ),
                  if (diff != 0) ...[
                    const SizedBox(width: 6),
                    Icon(
                      diff > 0
                          ? Icons.arrow_upward_rounded
                          : Icons.arrow_downward_rounded,
                      size: 14,
                      color: diff > 0 ? AppColors.onTime : AppColors.missed,
                    ),
                    Text(
                      arNum(diff.abs()),
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: diff > 0 ? AppColors.onTime : AppColors.missed,
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: metric.ratio,
                  minHeight: 8,
                  color: color,
                  backgroundColor: color.withValues(alpha: 0.13),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${arNum(metric.done)} من ${arNum(metric.total)} $unit${extra == null ? '' : ' · $extra'}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        if (onTap != null) ...[
          const SizedBox(width: 6),
          Icon(
            Icons.arrow_forward_ios_rounded,
            size: 14,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ],
      ],
    );
    return onTap == null
        ? row
        : InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(12),
            child: row,
          );
  }
}

/// شريط بيقسّم الصلوات: في وقتها / متأخر / قضاء / فاتت / ما اتسجلتش.
class _StatusBar extends StatelessWidget {
  const _StatusBar({required this.stats});
  final PeriodStats stats;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final total = stats.prayersTotal;
    if (total == 0) return const SizedBox.shrink();
    final parts = <(String, int, Color)>[
      for (final s in PrayerStatus.values)
        (s.arabicName, stats.countStatus(s), prayerStatusColor(s)),
      (
        'ما اتسجلتش',
        total - stats.prayersLogged,
        theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: SizedBox(
            height: 12,
            child: Row(
              children: [
                for (final p in parts)
                  if (p.$2 > 0)
                    Expanded(
                      flex: p.$2,
                      child: Container(color: p.$3),
                    ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 12,
          runSpacing: 4,
          children: [
            for (final p in parts)
              if (p.$2 > 0)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: p.$3,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${p.$1} ${arNum(p.$2)}',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
          ],
        ),
      ],
    );
  }
}

/// كل حاجات يوم واحد، وتقدر تسجّل أو تعدّل أي حاجة فيه (حتى لو يوم فات).
class _DayEditor extends StatelessWidget {
  const _DayEditor({required this.summary, required this.settings});
  final DaySummary summary;
  final AppSettings settings;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = summary;
    final date = DateTime.parse(s.day);
    final windows = PrayerTimesService(
      settings.latitude,
      settings.longitude,
    ).windowsFor(date);
    final now = DateTime.now();
    return Column(
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(
              children: [
                for (final w in windows)
                  _CheckRow(
                    icon: prayerIcon(w.prayer),
                    color: s.prayers[w.prayer] == null
                        ? AppColors.onTime
                        : prayerStatusColor(s.prayers[w.prayer]!),
                    title: 'صلاة ${w.prayer.arabicName}',
                    subtitle:
                        s.prayers[w.prayer]?.arabicName ??
                        (w.start.isAfter(now)
                            ? 'لسه ما جاش وقتها'
                            : 'ما اتسجلتش'),
                    done: s.prayers[w.prayer]?.isPrayed ?? false,
                    failed: s.prayers[w.prayer] == PrayerStatus.missed,
                    onTap: w.start.isAfter(now)
                        ? null
                        : () => showPrayerSheet(
                            context,
                            settings,
                            s.day,
                            w,
                            s.prayers[w.prayer],
                          ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(
              children: [
                _CheckRow(
                  icon: Icons.wb_sunny_rounded,
                  color: _azkarMorningColor,
                  title: 'أذكار الصباح',
                  subtitle:
                      '${arNum(s.morningDone)} من ${arNum(s.morningTotal)} ذكر',
                  done: s.morningComplete,
                  onTap: () => QuickLog.azkarCategory(
                    settings,
                    AzkarCategory.morning,
                    s.day,
                    !s.morningComplete,
                  ),
                ),
                _CheckRow(
                  icon: Icons.nights_stay_rounded,
                  color: _azkarEveningColor,
                  title: 'أذكار المساء',
                  subtitle:
                      '${arNum(s.eveningDone)} من ${arNum(s.eveningTotal)} ذكر',
                  done: s.eveningComplete,
                  onTap: () => QuickLog.azkarCategory(
                    settings,
                    AzkarCategory.evening,
                    s.day,
                    !s.eveningComplete,
                  ),
                ),
                if (s.wirdTotal > 0)
                  _CheckRow(
                    icon: Icons.blur_circular_rounded,
                    color: _wirdColor,
                    title: 'وردي اليومي',
                    subtitle:
                        '${arNum(s.wirdDone)} من ${arNum(s.wirdTotal)} ذكر',
                    done: s.wirdComplete,
                    onTap: () => QuickLog.azkarCategory(
                      settings,
                      AzkarCategory.personal,
                      s.day,
                      !s.wirdComplete,
                    ),
                  ),
                _CheckRow(
                  icon: Icons.menu_book_rounded,
                  color: AppColors.emerald,
                  title: 'ورد القرآن',
                  subtitle:
                      '${arNum(s.quranPages)} من ${arNum(s.quranTarget)} صفحة',
                  done: s.quranComplete,
                  onTap: () => showQuranLogSheet(context, settings, date),
                ),
              ],
            ),
          ),
        ),
        if (s.habitsDue.isNotEmpty) ...[
          const SizedBox(height: 10),
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(
                children: [
                  for (final h in s.habitsDue)
                    _CheckRow(
                      icon: habitIconFor(h.icon).$1,
                      color: habitIconFor(h.icon).$2,
                      title: h.name,
                      subtitle: h.kind == HabitKind.count
                          ? '${arNum(s.habitValues[h.id] ?? 0)} من ${arNum(h.target)} ${h.unit}'
                                .trim()
                          : (s.habitDone(h) ? 'اتعملت' : 'لسه'),
                      done: s.habitDone(h),
                      onTap: () {
                        HapticFeedback.lightImpact();
                        final v = s.habitValues[h.id] ?? 0;
                        QuickLog.habit(
                          settings,
                          s.day,
                          h,
                          h.kind == HabitKind.check
                              ? (v > 0 ? 0 : 1)
                              : (s.habitDone(h) ? 0 : h.target),
                        );
                      },
                    ),
                ],
              ),
            ),
          ),
        ],
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            'اضغط على أي حاجة عشان تسجّلها أو تلغيها',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}

class _CheckRow extends StatelessWidget {
  const _CheckRow({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.done,
    required this.onTap,
    this.failed = false,
  });
  final IconData icon;
  final Color color;
  final String title, subtitle;
  final bool done, failed;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListTile(
      onTap: onTap,
      leading: IconBadge(icon, color: color, size: 38),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: Text(subtitle),
      trailing: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: 30,
        height: 30,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: done
              ? AppColors.onTime
              : failed
              ? AppColors.missed
              : Colors.transparent,
          border: Border.all(
            color: done
                ? AppColors.onTime
                : failed
                ? AppColors.missed
                : theme.colorScheme.outlineVariant,
            width: 2,
          ),
        ),
        child: done || failed
            ? Icon(
                done ? Icons.check_rounded : Icons.close_rounded,
                color: Colors.white,
                size: 18,
              )
            : null,
      ),
    );
  }
}

class _StreakCard extends StatelessWidget {
  const _StreakCard({
    required this.icon,
    required this.color,
    required this.value,
    required this.label,
  });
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
            Row(
              children: [
                IconBadge(icon, color: color, size: 32),
                const Spacer(),
                if (value > 0)
                  const Icon(
                    Icons.local_fire_department_rounded,
                    color: AppColors.gold,
                    size: 20,
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              '${arNum(value)} يوم',
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
            SizedBox(
              height: 32,
              child: Text(
                label,
                maxLines: 2,
                style: TextStyle(
                  fontSize: 11.5,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
