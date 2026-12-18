import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../data/database.dart';
import '../data/settings.dart';
import '../models/prayer.dart';
import '../services/app_events.dart';
import '../services/prayer_times.dart';
import 'prayer_actions.dart';
import 'theme.dart';

/// تبويب الصلاة: مواقيت اليوم وتسجيلها، وتقويم الشهر.
class PrayerScreen extends StatefulWidget {
  const PrayerScreen({super.key, required this.settings});
  final AppSettings settings;

  @override
  State<PrayerScreen> createState() => _PrayerScreenState();
}

class _PrayerScreenState extends State<PrayerScreen> {
  bool _yesterday = false;
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  Map<String, Map<Prayer, PrayerStatus>> _monthData = {};
  final _timeFmt = DateFormat('h:mm a', 'ar');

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
    final from = DateTime(_month.year, _month.month, 1);
    final to = DateTime(_month.year, _month.month + 1, 0);
    final yesterday = DateTime(now.year, now.month, now.day - 1);
    final a = from.isBefore(yesterday) ? from : yesterday;
    final b = to.isAfter(now) ? to : now;
    final data = await AppDatabase.instance.statusesBetween(dayKey(a), dayKey(b));
    if (mounted) setState(() => _monthData = data);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final now = DateTime.now();
    final day = DateTime(now.year, now.month, now.day - (_yesterday ? 1 : 0));
    final key = dayKey(day);
    final times = PrayerTimesService(widget.settings.latitude, widget.settings.longitude);
    final windows = times.windowsFor(day);
    final statuses = _monthData[key] ?? {};

    return Scaffold(
      appBar: AppBar(title: const Text('الصلاة')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          SegmentedButton<bool>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: false, label: Text('النهارده')),
              ButtonSegment(value: true, label: Text('امبارح')),
            ],
            selected: {_yesterday},
            onSelectionChanged: (v) => setState(() => _yesterday = v.first),
          ),
          const SizedBox(height: 12),
          for (final w in windows) ...[
            _PrayerTile(
              window: w,
              status: statuses[w.prayer],
              now: now,
              timeFmt: _timeFmt,
              onTap: !w.start.isAfter(now)
                  ? () => quickMarkPrayer(context, widget.settings, key, w, statuses[w.prayer])
                  : null,
              onLongPress: !w.start.isAfter(now)
                  ? () => showPrayerSheet(context, widget.settings, key, w, statuses[w.prayer])
                  : null,
            ),
            const SizedBox(height: 8),
          ],
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text('الشروق ${_timeFmt.format(times.sunriseFor(day))} · اضغط مطولًا لتغيير الحالة',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          ),
          SectionHeader(
            DateFormat('MMMM y', 'ar').format(_month),
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              IconButton(
                onPressed: () {
                  setState(() => _month = DateTime(_month.year, _month.month - 1));
                  _load();
                },
                icon: const Icon(Icons.chevron_right_rounded),
              ),
              IconButton(
                onPressed: _month.year == now.year && _month.month == now.month
                    ? null
                    : () {
                        setState(() => _month = DateTime(_month.year, _month.month + 1));
                        _load();
                      },
                icon: const Icon(Icons.chevron_left_rounded),
              ),
            ]),
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: _MonthGrid(month: _month, data: _monthData),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 14,
            runSpacing: 6,
            children: [
              for (final s in PrayerStatus.values)
                Row(mainAxisSize: MainAxisSize.min, children: [
                  Container(
                      width: 10,
                      height: 10,
                      decoration:
                          BoxDecoration(color: prayerStatusColor(s), shape: BoxShape.circle)),
                  const SizedBox(width: 4),
                  Text(s.arabicName, style: theme.textTheme.bodySmall),
                ]),
            ],
          ),
          SectionHeader('إحصائيات الشهر'),
          _MonthStats(month: _month, data: _monthData),
        ],
      ),
    );
  }
}

class _PrayerTile extends StatelessWidget {
  const _PrayerTile({
    required this.window,
    required this.status,
    required this.now,
    required this.timeFmt,
    this.onTap,
    this.onLongPress,
  });
  final PrayerWindow window;
  final PrayerStatus? status;
  final DateTime now;
  final DateFormat timeFmt;
  final VoidCallback? onTap, onLongPress;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final started = !window.start.isAfter(now);
    final current = window.contains(now);
    final overdue = status == null && started && !window.end.isAfter(now);
    final color = status != null
        ? prayerStatusColor(status!)
        : overdue
            ? AppColors.missed
            : theme.colorScheme.primary;
    return Card(
      clipBehavior: Clip.antiAlias,
      shape: current
          ? RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
              side: BorderSide(color: theme.colorScheme.primary, width: 2))
          : null,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              IconBadge(prayerIcon(window.prayer), color: color),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(window.prayer.arabicName,
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
                    Text(
                      overdue
                          ? 'الوقت خلص ولسه ما اتسجلتش'
                          : current
                              ? 'الوقت داخل لحد ${timeFmt.format(window.end)}'
                              : 'لحد ${timeFmt.format(window.end)}',
                      style: TextStyle(
                          fontSize: 12,
                          color: overdue ? AppColors.missed : theme.colorScheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              Text(timeFmt.format(window.start),
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
              const SizedBox(width: 12),
              if (status != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(status!.arabicName,
                      style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 12)),
                )
              else if (started)
                FilledButton.tonal(
                  onPressed: onTap,
                  style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      minimumSize: const Size(0, 36)),
                  child: const Text('صليت'),
                )
              else
                Icon(Icons.schedule_rounded,
                    color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.5)),
            ],
          ),
        ),
      ),
    );
  }
}

class _MonthGrid extends StatelessWidget {
  const _MonthGrid({required this.month, required this.data});
  final DateTime month;
  final Map<String, Map<Prayer, PrayerStatus>> data;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final first = DateTime(month.year, month.month, 1);
    final daysIn = DateTime(month.year, month.month + 1, 0).day;
    // الأسبوع يبدأ السبت.
    final lead = (first.weekday + 1) % 7;
    final today = dayKey(DateTime.now());
    const names = ['سبت', 'أحد', 'اثنين', 'ثلاثاء', 'أربعاء', 'خميس', 'جمعة'];
    return Column(
      children: [
        Row(children: [
          for (final n in names)
            Expanded(
              child: Center(
                child: Text(n,
                    style: TextStyle(fontSize: 10.5, color: theme.colorScheme.onSurfaceVariant)),
              ),
            ),
        ]),
        const SizedBox(height: 6),
        GridView.count(
          crossAxisCount: 7,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          childAspectRatio: 0.82,
          children: [
            for (var i = 0; i < lead; i++) const SizedBox(),
            for (var d = 1; d <= daysIn; d++)
              _DayCell(
                day: d,
                statuses: data[dayKey(DateTime(month.year, month.month, d))] ?? {},
                isToday: dayKey(DateTime(month.year, month.month, d)) == today,
              ),
          ],
        ),
      ],
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({required this.day, required this.statuses, required this.isToday});
  final int day;
  final Map<Prayer, PrayerStatus> statuses;
  final bool isToday;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final allOnTime =
        statuses.length == 5 && statuses.values.every((s) => s == PrayerStatus.onTime);
    return Container(
      margin: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: allOnTime ? AppColors.onTime.withValues(alpha: 0.15) : null,
        borderRadius: BorderRadius.circular(10),
        border: isToday ? Border.all(color: theme.colorScheme.primary, width: 1.5) : null,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(arNum(day),
              style: TextStyle(
                  fontWeight: isToday ? FontWeight.w800 : FontWeight.w500, fontSize: 13)),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (final p in Prayer.values)
                Container(
                  width: 5,
                  height: 5,
                  margin: const EdgeInsets.symmetric(horizontal: 0.7),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: statuses[p] != null
                        ? prayerStatusColor(statuses[p]!)
                        : theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MonthStats extends StatelessWidget {
  const _MonthStats({required this.month, required this.data});
  final DateTime month;
  final Map<String, Map<Prayer, PrayerStatus>> data;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final prefix = dayKey(month).substring(0, 7);
    final days = data.entries.where((e) => e.key.startsWith(prefix));
    final counts = {for (final s in PrayerStatus.values) s: 0};
    final lateBy = {for (final p in Prayer.values) p: 0};
    for (final d in days) {
      for (final e in d.value.entries) {
        counts[e.value] = counts[e.value]! + 1;
        if (e.value != PrayerStatus.onTime) lateBy[e.key] = lateBy[e.key]! + 1;
      }
    }
    final total = counts.values.fold(0, (a, b) => a + b);
    final worst = lateBy.entries.reduce((a, b) => b.value > a.value ? b : a);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: total == 0
            ? const Text('لسه مفيش صلوات متسجلة في الشهر ده.')
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final s in PrayerStatus.values)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          SizedBox(width: 70, child: Text(s.arabicName)),
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: LinearProgressIndicator(
                                value: counts[s]! / total,
                                minHeight: 10,
                                color: prayerStatusColor(s),
                                backgroundColor: prayerStatusColor(s).withValues(alpha: 0.12),
                              ),
                            ),
                          ),
                          SizedBox(
                              width: 40,
                              child: Text(arNum(counts[s]!),
                                  textAlign: TextAlign.end,
                                  style: const TextStyle(fontWeight: FontWeight.w700))),
                        ],
                      ),
                    ),
                  if (worst.value > 0) ...[
                    const Divider(height: 24),
                    Row(children: [
                      const Icon(Icons.lightbulb_outline_rounded, color: AppColors.gold),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                            '${worst.key.arabicName} أكتر صلاة بتتأخر فيها الشهر ده، ركّز عليها.',
                            style: theme.textTheme.bodyMedium),
                      ),
                    ]),
                  ],
                ],
              ),
      ),
    );
  }
}
