import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../data/database.dart';
import '../data/settings.dart';
import '../models/entities.dart';
import '../models/prayer.dart';
import '../services/app_events.dart';
import '../services/notifications.dart';
import '../services/quran.dart';
import 'theme.dart';

/// تبويب القرآن: الورد اليومي وتقدم الختمة. القراءة من مصحفك، والتطبيق بيتابع بس.
class QuranScreen extends StatefulWidget {
  const QuranScreen({super.key, required this.settings});
  final AppSettings settings;

  @override
  State<QuranScreen> createState() => _QuranScreenState();
}

class _QuranScreenState extends State<QuranScreen> {
  QuranEntry? _today;
  List<QuranEntry> _week = [];

  AppSettings get s => widget.settings;
  DateTime get _date => DateTime.now();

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
    final from = DateTime(now.year, now.month, now.day - 6);
    final t = await AppDatabase.instance.quranFor(dayKey(now));
    final w = await AppDatabase.instance.quranBetween(dayKey(from), dayKey(now));
    if (mounted) {
      setState(() {
        _today = t;
        _week = w;
      });
    }
  }

  Future<void> _changed() async {
    AppEvents.changed();
    NotificationService.rescheduleAll(s);
    await _load();
  }

  Future<void> _logSheet() async {
    final pageCtrl = TextEditingController();
    final result = await showModalBottomSheet<(String, int)>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 24 + MediaQuery.of(ctx).viewInsets.bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('سجّل قراءتك',
                style: Theme.of(ctx).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text(
              s.quranPosition == 0
                  ? 'لسه ما بدأتش الختمة'
                  : 'كنت واقف عند صفحة ${arNum(s.quranPosition)} (الجزء ${arNum(juzOfPage(s.quranPosition))})',
              style: TextStyle(color: Theme.of(ctx).colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 16),
            const Text('قريت كام صفحة؟', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final n in [1, 2, 5, 10, 20])
                  ActionChip(
                    label: Text('+${arNum(n)}${n == 20 ? ' (جزء)' : ''}'),
                    onPressed: () => Navigator.pop(ctx, ('pages', n)),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            const Text('أو وصلت لصفحة رقم:', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: pageCtrl,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(hintText: 'من ١ لـ ٦٠٤'),
                  ),
                ),
                const SizedBox(width: 12),
                FilledButton(
                  onPressed: () {
                    final p = int.tryParse(pageCtrl.text);
                    if (p != null && p >= 1 && p <= quranPages) {
                      Navigator.pop(ctx, ('until', p));
                    }
                  },
                  child: const Text('سجّل'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
    if (result == null) return;
    HapticFeedback.mediumImpact();
    final q = QuranService(s);
    final khatmasBefore = s.khatmas;
    if (result.$1 == 'pages') {
      await q.readPages(_date, result.$2);
    } else {
      await q.readUntil(_date, result.$2);
    }
    await _changed();
    if (mounted && s.khatmas > khatmasBefore) {
      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          icon: const Icon(Icons.celebration_rounded, color: AppColors.gold, size: 40),
          title: const Text('مبروك ختمت القرآن!'),
          content: Text(
              'دي الختمة رقم ${arNum(s.khatmas)}. اللهم ارحمني بالقرآن واجعله لي إمامًا ونورًا وهدى ورحمة.',
              textAlign: TextAlign.center),
          actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('آمين'))],
        ),
      );
    }
  }

  Future<void> _settingsSheet() async {
    var target = s.quranDailyPages;
    var reminder = s.quranReminder;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          final remaining = quranPages - s.quranPosition;
          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('هدف القرآن',
                    style: Theme.of(ctx).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(height: 12),
                const Text('صفحات كل يوم', style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final n in [5, 10, 20, 40])
                    ChoiceChip(
                      label: Text(n == 20 ? 'جزء (٢٠)' : n == 40 ? 'جزءين (٤٠)' : '${arNum(n)} صفحات'),
                      selected: target == n,
                      onSelected: (_) => setSheet(() => target = n),
                    ),
                ]),
                const SizedBox(height: 12),
                const Text('أو اختار هتختم في قد إيه', style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final d in [7, 15, 30, 60])
                    ActionChip(
                      label: Text('${arNum(d)} يوم'),
                      onPressed: () => setSheet(() => target = (remaining / d).ceil().clamp(1, 604)),
                    ),
                ]),
                const SizedBox(height: 8),
                Text('الهدف دلوقتي: ${arNum(target)} صفحة يوميًا، هتختم بعد حوالي ${arNum((remaining / target).ceil())} يوم',
                    style: TextStyle(color: Theme.of(ctx).colorScheme.primary, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('تذكير يومي'),
                  subtitle: Text(AppSettings.parseTime(reminder) == null ? 'مقفول' : 'الساعة $reminder'),
                  value: AppSettings.parseTime(reminder) != null,
                  onChanged: (v) async {
                    if (!v) return setSheet(() => reminder = '');
                    final t = await showTimePicker(
                        context: ctx, initialTime: const TimeOfDay(hour: 20, minute: 0));
                    if (t != null) setSheet(() => reminder = AppSettings.formatTime(t.hour, t.minute));
                  },
                ),
                const SizedBox(height: 8),
                FilledButton(
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                  onPressed: () async {
                    await s.setQuranDailyPages(target);
                    await s.setQuranReminder(reminder);
                    if (ctx.mounted) Navigator.pop(ctx);
                  },
                  child: const Text('احفظ'),
                ),
                if (_today != null)
                  TextButton(
                    onPressed: () async {
                      await QuranService(s).undoDay(_date);
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
                    child: const Text('امسح قراءة النهارده (لو سجلت غلط)'),
                  ),
              ],
            ),
          );
        },
      ),
    );
    await _changed();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pages = _today?.pages ?? 0;
    final target = s.quranDailyPages;
    final pos = s.quranPosition;
    final remaining = quranPages - pos;
    final daysLeft = (remaining / target).ceil();
    final finish = DateTime.now().add(Duration(days: daysLeft));
    return Scaffold(
      appBar: AppBar(
        title: const Text('القرآن'),
        actions: [
          IconButton(onPressed: _settingsSheet, icon: const Icon(Icons.tune_rounded)),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          GradientCard(
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('ورد النهارده',
                              style: TextStyle(color: Colors.white70)),
                          const SizedBox(height: 6),
                          Text('${arNum(pages)} / ${arNum(target)} صفحة',
                              style: const TextStyle(
                                  color: Colors.white, fontSize: 26, fontWeight: FontWeight.w800)),
                          const SizedBox(height: 6),
                          Text(
                            pages >= target
                                ? 'ما شاء الله، خلصت وردك 🤍'
                                : 'فاضلك ${arNum(target - pages)} صفحة',
                            style: const TextStyle(color: AppColors.gold, fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                    ),
                    ProgressRing(
                      value: target == 0 ? 0 : pages / target,
                      size: 90,
                      stroke: 9,
                      color: AppColors.gold,
                      track: Colors.white24,
                      child: const Icon(Icons.menu_book_rounded, color: Colors.white, size: 32),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: AppColors.deep,
                    minimumSize: const Size.fromHeight(50),
                  ),
                  onPressed: _logSheet,
                  icon: const Icon(Icons.bookmark_added_rounded),
                  label: const Text('قريت، سجّل'),
                ),
              ],
            ),
          ),
          SectionHeader('الختمة'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      _Stat(label: 'الصفحة', value: pos == 0 ? '—' : arNum(pos)),
                      _Stat(label: 'الجزء', value: pos == 0 ? '—' : arNum(juzOfPage(pos))),
                      _Stat(label: 'ختمات', value: arNum(s.khatmas)),
                    ],
                  ),
                  const SizedBox(height: 16),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: LinearProgressIndicator(
                      value: pos / quranPages,
                      minHeight: 12,
                      backgroundColor: theme.colorScheme.primary.withValues(alpha: 0.12),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${arNum((pos / quranPages * 100).toStringAsFixed(0))}٪ من الختمة · '
                    'بالمعدل ده هتختم يوم ${DateFormat('d MMMM', 'ar').format(finish)}',
                    style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
          ),
          SectionHeader('آخر ٧ أيام'),
          Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 18, 12, 12),
              child: _WeekBars(entries: _week, target: target),
            ),
          ),
          const SizedBox(height: 12),
          Text('بتقرأ من مصحفك، والتطبيق بيفكرك ويتابع معاك بس.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});
  final String label, value;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(
          children: [
            Text(value, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
            Text(label,
                style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
          ],
        ),
      );
}

class _WeekBars extends StatelessWidget {
  const _WeekBars({required this.entries, required this.target});
  final List<QuranEntry> entries;
  final int target;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final now = DateTime.now();
    final byDay = {for (final e in entries) e.day: e.pages};
    final days = [for (var i = 6; i >= 0; i--) DateTime(now.year, now.month, now.day - i)];
    final maxV = [target, ...byDay.values].reduce((a, b) => a > b ? a : b).toDouble();
    return SizedBox(
      height: 150,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final d in days)
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(arNum(byDay[dayKey(d)] ?? 0),
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 500),
                    height: 100 * ((byDay[dayKey(d)] ?? 0) / (maxV == 0 ? 1 : maxV)) + 4,
                    margin: const EdgeInsets.symmetric(horizontal: 6),
                    decoration: BoxDecoration(
                      color: (byDay[dayKey(d)] ?? 0) >= target
                          ? AppColors.emerald
                          : AppColors.emerald.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(DateFormat('E', 'ar').format(d),
                      style: TextStyle(fontSize: 10, color: theme.colorScheme.onSurfaceVariant)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
