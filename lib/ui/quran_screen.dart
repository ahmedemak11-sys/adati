import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../data/database.dart';
import '../data/settings.dart';
import '../models/entities.dart';
import '../models/prayer.dart';
import '../services/app_events.dart';
import '../services/quran.dart';
import 'quran_log_sheet.dart';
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pages = _today?.pages ?? 0;
    final target = s.quranDailyPages;
    final pos = s.quranPosition;
    final remaining = quranPages - pos;
    final daysLeft = (remaining / target).ceil();
    final finish = DateTime.now().add(Duration(days: daysLeft));
    final (from, to) = QuranService(s).wirdRange(pages);
    return Scaffold(
      appBar: AppBar(
        title: const Text('القرآن'),
        actions: [
          IconButton(
              tooltip: 'غيّر وردك',
              onPressed: () => showQuranGoalSheet(context, s),
              icon: const Icon(Icons.tune_rounded)),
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
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              'من صفحة ${arNum(from)} لصفحة ${arNum(to)}\n'
                              '${juzLabel(from)}${juzOfPage(to) != juzOfPage(from) ? ' – ${juzLabel(to)}' : ''}',
                              style: const TextStyle(
                                  color: Colors.white, fontWeight: FontWeight.w600, height: 1.5),
                            ),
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
                  onPressed: () => showQuranLogSheet(context, s, _date),
                  icon: const Icon(Icons.bookmark_added_rounded),
                  label: const Text('قريت، سجّل'),
                ),
              ],
            ),
          ),
          SectionHeader('هدفك'),
          Card(
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => showQuranGoalSheet(context, s),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    const IconBadge(Icons.flag_rounded, color: AppColors.gold),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${arNum(target)} صفحة كل يوم${target == 20 ? ' (جزء)' : ''}',
                              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                          const SizedBox(height: 2),
                          Text(
                            AppSettings.parseTime(s.quranReminder) == null
                                ? 'من غير تذكير'
                                : 'بيفكرك الساعة ${prettyTime(s.quranReminder)}',
                            style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                    FilledButton.tonalIcon(
                      onPressed: () => showQuranGoalSheet(context, s),
                      icon: const Icon(Icons.edit_rounded, size: 18),
                      label: const Text('غيّر'),
                    ),
                  ],
                ),
              ),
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
