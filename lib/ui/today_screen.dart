import 'dart:async';

import 'package:flutter/services.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../data/database.dart';
import '../data/settings.dart';
import '../models/entities.dart';
import '../models/prayer.dart';
import '../services/app_events.dart';
import '../services/notifications.dart';
import '../services/prayer_times.dart';
import '../services/progress.dart';
import '../services/updates.dart';
import '../services/logging.dart';
import '../services/quran.dart';
import 'habit_detail_screen.dart';
import 'habit_edit_sheet.dart';
import 'prayer_actions.dart';
import 'quran_log_sheet.dart';
import 'settings_screen.dart';
import 'theme.dart';
import 'update_dialog.dart';
import 'zikr_session_screen.dart';

/// الشاشة الرئيسية "يومي": الصلاة الجاية ومهام النهارده كلها.
class TodayScreen extends StatefulWidget {
  const TodayScreen({super.key, required this.settings});
  final AppSettings settings;

  @override
  State<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends State<TodayScreen> with WidgetsBindingObserver {
  late PrayerTimesService _times;
  DaySummary? _summary;
  DateTime _now = DateTime.now();
  Timer? _ticker;
  AppUpdate? _update;
  Map<String, Map<int, int>> _habitWeek = {};

  final _timeFmt = DateFormat('h:mm a', 'ar');
  final _dateFmt = DateFormat('EEEE، d MMMM', 'ar');

  AppSettings get settings => widget.settings;
  DateTime get _today => DateTime(_now.year, _now.month, _now.day);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _times = PrayerTimesService(settings.latitude, settings.longitude);
    AppEvents.dataVersion.addListener(_load);
    NotificationService.onPrayerLogged = _load;
    _ticker = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!mounted) return;
      final before = _today;
      setState(() => _now = DateTime.now());
      if (_today != before) _load();
    });
    _load();
    NotificationService.rescheduleAll(settings);
    _checkUpdate();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    AppEvents.dataVersion.removeListener(_load);
    _ticker?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _now = DateTime.now();
      _times = PrayerTimesService(settings.latitude, settings.longitude);
      _load();
      NotificationService.rescheduleAll(settings);
      _checkUpdate();
    }
  }

  Future<void> _checkUpdate() async {
    final u = await UpdateService.check();
    if (mounted) setState(() => _update = u);
  }

  Future<void> _load() async {
    final s = await ProgressService(settings).summary(_today);
    final w = await AppDatabase.instance.habitValuesBetween(
        dayKey(_today.subtract(const Duration(days: 6))), dayKey(_today));
    if (mounted) {
      setState(() {
        _summary = s;
        _habitWeek = w;
      });
    }
  }

  String _countdown(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes.remainder(60) + (d.inSeconds.remainder(60) > 0 ? 1 : 0);
    if (h == 0) return '${arNum(m)} دقيقة';
    if (m == 0) return '${arNum(h)} ساعة';
    return '${arNum(h)} س و${arNum(m)} د';
  }

  String get _greeting {
    final h = _now.hour;
    if (h < 12) return 'صباح الخير';
    if (h < 17) return 'نهارك سعيد';
    return 'مساء الخير';
  }

  Future<void> _openSettings() async {
    final changed = await Navigator.of(context).push<bool>(
        MaterialPageRoute(builder: (_) => SettingsScreen(settings: settings)));
    if (changed == true) {
      setState(() => _times = PrayerTimesService(settings.latitude, settings.longitude));
      AppEvents.changed();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = _summary;
    final hijri = HijriCalendar.fromDate(_now);
    return SafeArea(
      child: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_greeting,
                          style: theme.textTheme.headlineSmall
                              ?.copyWith(fontWeight: FontWeight.w800)),
                      const SizedBox(height: 2),
                      Text(
                        '${_dateFmt.format(_now)} · ${arNum(hijri.hDay)} ${hijri.longMonthName} ${arNum(hijri.hYear)}',
                        style: theme.textTheme.bodyMedium
                            ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                IconButton.filledTonal(
                  onPressed: _openSettings,
                  icon: const Icon(Icons.tune_rounded),
                  tooltip: 'الإعدادات',
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (_update != null) ...[
              UpdateBanner(update: _update!),
              const SizedBox(height: 12),
            ],
            _header(theme, s),
            SectionHeader('صلوات النهارده'),
            _prayerRow(s),
            _hint('اضغط على الصلاة لما تصليها، ولو عاوز تختار (متأخر، قضاء…) اضغط ضغطة طويلة'),
            SectionHeader('مهام النهارده'),
            if (s != null) ..._tasks(s),
            SectionHeader(
              'عاداتي',
              trailing: TextButton.icon(
                onPressed: () => showHabitEditor(context, settings),
                icon: const Icon(Icons.add_rounded),
                label: const Text('عادة جديدة'),
              ),
            ),
            if (s != null) ..._habits(s),
            if (s != null && s.habitsDue.isNotEmpty)
              _hint('اضغط على العادة عشان تسجّلها، وضغطة طويلة تفتح تفاصيلها وتقويمها'),
          ],
        ),
      ),
    );
  }

  Widget _header(ThemeData theme, DaySummary? s) {
    final next = _times.nextPrayer(_now);
    final current = _times.currentPrayer(_now);
    const white = Colors.white;
    return GradientCard(
      gradient: _now.hour >= 18 || _now.hour < 5
          ? AppColors.nightGradient
          : AppColors.headerGradient,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('الصلاة الجاية',
                    style: TextStyle(color: white.withValues(alpha: 0.8), fontSize: 13)),
                const SizedBox(height: 6),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(next.prayer.arabicName,
                        style: const TextStyle(
                            color: white, fontSize: 30, fontWeight: FontWeight.w800)),
                    const SizedBox(width: 10),
                    Text(_timeFmt.format(next.start),
                        style: TextStyle(
                            color: white.withValues(alpha: 0.9),
                            fontSize: 18,
                            fontWeight: FontWeight.w600)),
                  ],
                ),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: white.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text('بعد ${_countdown(next.start.difference(_now))}',
                      style: const TextStyle(color: white, fontWeight: FontWeight.w600)),
                ),
                if (current != null &&
                    s != null &&
                    !s.prayers.containsKey(current.prayer)) ...[
                  const SizedBox(height: 10),
                  Text(
                    'وقت ${current.prayer.arabicName} داخل، فاضل ${_countdown(current.end.difference(_now))}',
                    style: const TextStyle(color: AppColors.gold, fontWeight: FontWeight.w700),
                  ),
                ],
                const SizedBox(height: 10),
                Row(children: [
                  Icon(Icons.place_rounded, size: 15, color: white.withValues(alpha: 0.75)),
                  const SizedBox(width: 4),
                  Text(settings.locationName,
                      style: TextStyle(color: white.withValues(alpha: 0.75), fontSize: 12)),
                ]),
              ],
            ),
          ),
          ProgressRing(
            value: s?.ratio ?? 0,
            size: 92,
            stroke: 9,
            color: AppColors.gold,
            track: white.withValues(alpha: 0.18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('${arNum(((s?.ratio ?? 0) * 100).round())}٪',
                    style: const TextStyle(
                        color: white, fontSize: 20, fontWeight: FontWeight.w800)),
                Text('إنجاز اليوم',
                    style: TextStyle(color: white.withValues(alpha: 0.8), fontSize: 10)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _prayerRow(DaySummary? s) {
    final windows = _times.windowsFor(_today);
    final day = dayKey(_today);
    return Row(
      children: [
        for (final w in windows)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: _PrayerChip(
                window: w,
                status: s?.prayers[w.prayer],
                now: _now,
                time: _timeFmt.format(w.start),
                onTap: !w.start.isAfter(_now)
                    ? () => quickMarkPrayer(context, settings, day, w, s?.prayers[w.prayer])
                    : null,
                onLongPress: !w.start.isAfter(_now)
                    ? () => showPrayerSheet(context, settings, day, w, s?.prayers[w.prayer])
                    : null,
              ),
            ),
          ),
      ],
    );
  }

  Widget _hint(String text) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
        child: Text(text,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant)),
      );

  Future<void> _quickAzkar(AzkarCategory c, String name) async {
    HapticFeedback.mediumImpact();
    final day = dayKey(_today);
    final before = await AppDatabase.instance.azkarDone(day);
    await QuickLog.azkarCategory(settings, c, day, true);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text('سجّلت $name كاملة، تقبّل الله'),
        action: SnackBarAction(
          label: 'تراجع',
          onPressed: () async {
            for (final z in await AppDatabase.instance.azkar(c)) {
              await AppDatabase.instance.setZikrDone(day, z.id, before[z.id] ?? 0);
            }
            AppEvents.changed();
            NotificationService.rescheduleAll(settings);
          },
        ),
      ));
  }

  void _openAzkar(AzkarCategory c) => Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => ZikrSessionScreen(category: c, settings: settings)));

  List<Widget> _tasks(DaySummary s) {
    final morningTime = _now.isBefore(_times.windowsFor(_today)[1].start);
    final morning = _TaskCard(
      icon: Icons.wb_sunny_rounded,
      color: const Color(0xFFF08C2E),
      title: 'أذكار الصباح',
      subtitle: s.morningComplete
          ? 'خلصتها، تقبّل الله'
          : '${arNum(s.morningDone)} من ${arNum(s.morningTotal)} ذكر',
      value: s.morningTotal == 0 ? 0 : s.morningDone / s.morningTotal,
      done: s.morningComplete,
      onTap: () => _openAzkar(AzkarCategory.morning),
      onQuickDone: () => _quickAzkar(AzkarCategory.morning, 'أذكار الصباح'),
    );
    final evening = _TaskCard(
      icon: Icons.nights_stay_rounded,
      color: const Color(0xFF5B7CFA),
      title: 'أذكار المساء',
      subtitle: s.eveningComplete
          ? 'خلصتها، تقبّل الله'
          : '${arNum(s.eveningDone)} من ${arNum(s.eveningTotal)} ذكر',
      value: s.eveningTotal == 0 ? 0 : s.eveningDone / s.eveningTotal,
      done: s.eveningComplete,
      onTap: () => _openAzkar(AzkarCategory.evening),
      onQuickDone: () => _quickAzkar(AzkarCategory.evening, 'أذكار المساء'),
    );
    return [
      if (morningTime) morning else evening,
      const SizedBox(height: 10),
      _TaskCard(
        icon: Icons.menu_book_rounded,
        color: AppColors.emerald,
        title: 'ورد القرآن',
        subtitle: s.quranComplete
            ? 'قريت ${arNum(s.quranPages)} صفحة، ما شاء الله'
            : '${arNum(s.quranPages)} من ${arNum(s.quranTarget)} صفحة · '
                'من ص ${arNum(QuranService(settings).wirdRange(s.quranPages).$1)} '
                'لـ ${arNum(QuranService(settings).wirdRange(s.quranPages).$2)}',
        value: s.quranTarget == 0 ? 0 : s.quranPages / s.quranTarget,
        done: s.quranComplete,
        onTap: () => showQuranLogSheet(context, settings, _today),
      ),
      const SizedBox(height: 10),
      if (s.wirdTotal > 0) ...[
        _TaskCard(
          icon: Icons.blur_circular_rounded,
          color: const Color(0xFF7C5CFA),
          title: 'وردي اليومي',
          subtitle: s.wirdComplete
              ? 'خلصت وردك كله'
              : '${arNum(s.wirdDone)} من ${arNum(s.wirdTotal)} ذكر',
          value: s.wirdDone / s.wirdTotal,
          done: s.wirdComplete,
          onTap: () => _openAzkar(AzkarCategory.personal),
          onQuickDone: () => _quickAzkar(AzkarCategory.personal, 'وردك'),
        ),
        const SizedBox(height: 10),
      ],
      if (morningTime) evening else morning,
    ];
  }

  List<Widget> _habits(DaySummary s) {
    if (s.habitsDue.isEmpty) {
      return [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('ضيف عادة تتابعها كل يوم أو في أيام معينة:'),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final p in habitPresets)
                      ActionChip(
                        avatar: Icon(habitIconFor(p.icon).$1,
                            size: 18, color: habitIconFor(p.icon).$2),
                        label: Text(p.name),
                        onPressed: () => showHabitEditor(context, settings,
                            habit: Habit(
                              name: p.name,
                              icon: p.icon,
                              kind: p.kind,
                              target: p.target,
                              unit: p.unit,
                              weekdays: p.weekdays,
                            )),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ];
    }
    return [
      for (final h in s.habitsDue) ...[
        _HabitTile(
          habit: h,
          value: s.habitValues[h.id] ?? 0,
          onChanged: (v) async {
            HapticFeedback.lightImpact();
            await AppDatabase.instance.setHabitValue(dayKey(_today), h.id!, v);
            AppEvents.changed();
            NotificationService.rescheduleAll(settings);
          },
          week: [
            for (var i = 6; i >= 0; i--)
              () {
                final d = _today.subtract(Duration(days: i));
                if (!h.isDueOn(d)) return null;
                return (_habitWeek[dayKey(d)]?[h.id] ?? 0) >= h.target;
              }(),
          ],
          onEdit: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => HabitDetailScreen(habit: h, settings: settings))),
        ),
        const SizedBox(height: 10),
      ],
    ];
  }
}

class _PrayerChip extends StatelessWidget {
  const _PrayerChip({
    required this.window,
    required this.status,
    required this.now,
    required this.time,
    this.onTap,
    this.onLongPress,
  });
  final PrayerWindow window;
  final PrayerStatus? status;
  final DateTime now;
  final String time;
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
            : current
                ? theme.colorScheme.primary
                : theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.4);
    return Material(
      color: theme.colorScheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        borderRadius: BorderRadius.circular(18),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: current && status == null ? color : Colors.transparent,
              width: 2,
            ),
          ),
          child: Column(
            children: [
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                child: Container(
                  key: ValueKey(status),
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: status != null ? color : color.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    status != null ? prayerStatusIcon(status!) : prayerIcon(window.prayer),
                    color: status != null ? Colors.white : color,
                    size: 20,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(window.prayer.arabicName,
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
              Text(time,
                  style: TextStyle(
                      fontSize: 10.5, color: theme.colorScheme.onSurfaceVariant)),
            ],
          ),
        ),
      ),
    );
  }
}

class _TaskCard extends StatelessWidget {
  const _TaskCard({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.done,
    required this.onTap,
    this.onQuickDone,
  });
  final IconData icon;
  final Color color;
  final String title, subtitle;
  final double value;
  final bool done;
  final VoidCallback onTap;
  final VoidCallback? onQuickDone;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              IconBadge(icon, color: color),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                    const SizedBox(height: 2),
                    Text(subtitle,
                        style: TextStyle(
                            color: Theme.of(context).colorScheme.onSurfaceVariant)),
                  ],
                ),
              ),
              if (!done && onQuickDone != null)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 6),
                  child: IconButton(
                    tooltip: 'خلصتها كلها',
                    onPressed: onQuickDone,
                    icon: const Icon(Icons.done_all_rounded),
                    color: AppColors.onTime,
                  ),
                ),
              ProgressRing(
                value: value,
                size: 42,
                stroke: 5,
                color: done ? AppColors.onTime : color,
                child: done
                    ? const Icon(Icons.check_rounded, color: AppColors.onTime, size: 20)
                    : Icon(Icons.arrow_forward_ios_rounded,
                        size: 14, color: Theme.of(context).colorScheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HabitTile extends StatelessWidget {
  const _HabitTile({
    required this.habit,
    required this.value,
    required this.onChanged,
    required this.onEdit,
    required this.week,
  });
  final Habit habit;
  final int value;

  /// آخر ٧ أيام (الأقدم الأول): true اتعملت، false فاتت، null مش من أيامها.
  final List<bool?> week;
  final ValueChanged<int> onChanged;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final (icon, color) = habitIconFor(habit.icon);
    final done = value >= habit.target;
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onLongPress: onEdit,
        onTap: habit.kind == HabitKind.check
            ? () => onChanged(done ? 0 : 1)
            : () => onChanged(value + 1),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              IconBadge(icon, color: color),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(habit.name,
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                          decoration: done && habit.kind == HabitKind.check
                              ? TextDecoration.lineThrough
                              : null,
                        )),
                    if (habit.kind == HabitKind.count)
                      Text(
                          '${arNum(value)} من ${arNum(habit.target)} ${habit.unit}'.trim(),
                          style: TextStyle(color: theme.colorScheme.onSurfaceVariant)),
                    const SizedBox(height: 6),
                    Row(children: [
                      for (final (i, d) in week.indexed)
                        Container(
                          width: 9,
                          height: 9,
                          margin: const EdgeInsetsDirectional.only(end: 4),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: d == true
                                ? color
                                : d == false
                                    ? theme.colorScheme.outlineVariant
                                        .withValues(alpha: i == 6 ? 0.9 : 0.6)
                                    : Colors.transparent,
                            border: d == null
                                ? Border.all(color: theme.colorScheme.outlineVariant, width: 1)
                                : null,
                          ),
                        ),
                      const SizedBox(width: 2),
                      Text('آخر ٧ أيام',
                          style: TextStyle(
                              fontSize: 10.5, color: theme.colorScheme.onSurfaceVariant)),
                    ]),
                  ],
                ),
              ),
              if (habit.kind == HabitKind.count && value > 0)
                IconButton(
                  onPressed: () => onChanged(value - 1),
                  icon: const Icon(Icons.remove_rounded),
                ),
              AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: done ? AppColors.onTime : Colors.transparent,
                  border: Border.all(
                      color: done ? AppColors.onTime : theme.colorScheme.outlineVariant,
                      width: 2),
                ),
                child: Icon(
                  done
                      ? Icons.check_rounded
                      : (habit.kind == HabitKind.count ? Icons.add_rounded : null),
                  color: done ? Colors.white : theme.colorScheme.onSurfaceVariant,
                  size: 20,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
