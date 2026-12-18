import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../data/database.dart';
import '../data/settings.dart';
import '../models/entities.dart';
import '../models/prayer.dart';
import '../services/app_events.dart';
import '../services/logging.dart';
import 'habit_edit_sheet.dart';
import 'theme.dart';

/// صفحة عادة واحدة: تقويم الشهر (تقدر تسجّل أي يوم فات) والإحصائيات.
class HabitDetailScreen extends StatefulWidget {
  const HabitDetailScreen({super.key, required this.habit, required this.settings});
  final Habit habit;
  final AppSettings settings;

  @override
  State<HabitDetailScreen> createState() => _HabitDetailScreenState();
}

class _HabitDetailScreenState extends State<HabitDetailScreen> {
  late Habit _habit = widget.habit;
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  Map<String, int> _values = {};
  Map<String, int> _yearValues = {};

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

  DateTime get _today {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  Future<void> _load() async {
    final db = AppDatabase.instance;
    final habits = await db.habits();
    final fresh = habits.where((h) => h.id == widget.habit.id).firstOrNull;
    if (fresh == null) {
      // العادة اتمسحت من شاشة التعديل.
      if (mounted) Navigator.pop(context);
      return;
    }
    final from = DateTime(_month.year, _month.month, 1);
    final to = DateTime(_month.year, _month.month + 1, 0);
    final m = await db.habitValuesBetween(dayKey(from), dayKey(to));
    final y = await db.habitValuesBetween(
        dayKey(_today.subtract(const Duration(days: 365))), dayKey(_today));
    if (!mounted) return;
    setState(() {
      _habit = fresh;
      _values = {for (final e in m.entries) e.key: e.value[fresh.id] ?? 0};
      _yearValues = {for (final e in y.entries) e.key: e.value[fresh.id] ?? 0};
    });
  }

  bool _done(int v) => v >= _habit.target;

  int get _streak {
    var d = _today;
    if (!_habit.isDueOn(d) || !_done(_yearValues[dayKey(d)] ?? 0)) {
      d = d.subtract(const Duration(days: 1));
    }
    var n = 0;
    for (var i = 0; i < 366; i++) {
      if (_habit.isDueOn(d)) {
        if (!_done(_yearValues[dayKey(d)] ?? 0)) break;
        n++;
      }
      d = DateTime(d.year, d.month, d.day - 1);
    }
    return n;
  }

  (int, int) get _monthRate {
    var due = 0, done = 0;
    final last = DateTime(_month.year, _month.month + 1, 0);
    for (var d = DateTime(_month.year, _month.month, 1);
        !d.isAfter(last) && !d.isAfter(_today);
        d = DateTime(d.year, d.month, d.day + 1)) {
      if (!_habit.isDueOn(d)) continue;
      due++;
      if (_done(_values[dayKey(d)] ?? 0)) done++;
    }
    return (done, due);
  }

  Future<void> _tapDay(DateTime d) async {
    final key = dayKey(d);
    final v = _values[key] ?? 0;
    HapticFeedback.lightImpact();
    if (_habit.kind == HabitKind.check) {
      await QuickLog.habit(widget.settings, key, _habit, v > 0 ? 0 : 1);
      return;
    }
    var value = v;
    final result = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(DateFormat('EEEE d MMMM', 'ar').format(d),
                  style: Theme.of(ctx).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton.filledTonal(
                      onPressed: value > 0 ? () => set(() => value--) : null,
                      icon: const Icon(Icons.remove_rounded)),
                  SizedBox(
                    width: 120,
                    child: Column(children: [
                      Text(arNum(value),
                          style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w800)),
                      Text('من ${arNum(_habit.target)} ${_habit.unit}'.trim()),
                    ]),
                  ),
                  IconButton.filledTonal(
                      onPressed: () => set(() => value++), icon: const Icon(Icons.add_rounded)),
                ],
              ),
              const SizedBox(height: 16),
              FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                onPressed: () => Navigator.pop(ctx, value),
                child: const Text('احفظ'),
              ),
            ],
          ),
        ),
      ),
    );
    if (result != null) await QuickLog.habit(widget.settings, key, _habit, result);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (icon, color) = habitIconFor(_habit.icon);
    final (done, due) = _monthRate;
    final isCurrentMonth =
        _month.year == _today.year && _month.month == _today.month;
    final total = _yearValues.values.where(_done).length;
    return Scaffold(
      appBar: AppBar(
        title: Text(_habit.name),
        actions: [
          IconButton(
            tooltip: 'تعديل',
            onPressed: () => showHabitEditor(context, widget.settings, habit: _habit),
            icon: const Icon(Icons.edit_rounded),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          Row(children: [
            _Stat(icon: Icons.local_fire_department_rounded, color: AppColors.gold,
                value: arNum(_streak), label: 'سلسلة حالية'),
            const SizedBox(width: 10),
            _Stat(icon: Icons.pie_chart_rounded, color: color,
                value: '${arNum(due == 0 ? 0 : (done * 100 / due).round())}٪',
                label: isCurrentMonth ? 'الشهر ده' : 'في الشهر ده'),
            const SizedBox(width: 10),
            _Stat(icon: Icons.event_available_rounded, color: AppColors.onTime,
                value: arNum(total), label: 'يوم آخر سنة'),
          ]),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  Row(
                    children: [
                      IconButton(
                        tooltip: 'الشهر اللي قبله',
                        onPressed: () {
                          setState(() => _month = DateTime(_month.year, _month.month - 1));
                          _load();
                        },
                        icon: const Icon(Icons.chevron_left_rounded),
                      ),
                      Expanded(
                        child: Text(DateFormat('MMMM y', 'ar').format(_month),
                            textAlign: TextAlign.center,
                            style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                      ),
                      IconButton(
                        tooltip: 'الشهر اللي بعده',
                        onPressed: isCurrentMonth
                            ? null
                            : () {
                                setState(() => _month = DateTime(_month.year, _month.month + 1));
                                _load();
                              },
                        icon: const Icon(Icons.chevron_right_rounded),
                      ),
                    ],
                  ),
                  _calendar(color),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              IconBadge(icon, color: color, size: 34),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                    'اضغط على أي يوم عشان تسجّله أو تلغيه. الأيام الباهتة مش من أيام العادة.',
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _calendar(Color color) {
    final theme = Theme.of(context);
    final count = DateTime(_month.year, _month.month + 1, 0).day;
    final lead = (_month.weekday + 1) % 7;
    const names = ['س', 'ح', 'ن', 'ث', 'ر', 'خ', 'ج'];
    return GridView.count(
      crossAxisCount: 7,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      children: [
        for (final n in names)
          Center(
              child: Text(n,
                  style: TextStyle(
                      fontWeight: FontWeight.w700, color: theme.colorScheme.onSurfaceVariant))),
        for (var i = 0; i < lead; i++) const SizedBox.shrink(),
        for (var d = 1; d <= count; d++)
          Builder(builder: (context) {
            final date = DateTime(_month.year, _month.month, d);
            final future = date.isAfter(_today);
            final dueDay = _habit.isDueOn(date);
            final v = _values[dayKey(date)] ?? 0;
            final ok = _done(v);
            final partial = !ok && v > 0;
            final missed = dueDay && !future && !ok && date != _today;
            return InkWell(
              onTap: future ? null : () => _tapDay(date),
              customBorder: const CircleBorder(),
              child: Container(
                margin: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: ok
                      ? color
                      : partial
                          ? color.withValues(alpha: 0.3)
                          : Colors.transparent,
                  border: date == _today
                      ? Border.all(color: AppColors.gold, width: 2)
                      : missed
                          ? Border.all(color: AppColors.missed.withValues(alpha: 0.5), width: 1.5)
                          : null,
                ),
                child: Center(
                  child: Text(arNum(d),
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: ok
                            ? Colors.white
                            : future || !dueDay
                                ? theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.35)
                                : theme.colorScheme.onSurface,
                      )),
                ),
              ),
            );
          }),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.icon, required this.color, required this.value, required this.label});
  final IconData icon;
  final Color color;
  final String value, label;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                Icon(icon, color: color),
                const SizedBox(height: 6),
                Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                Text(label,
                    style: TextStyle(
                        fontSize: 11.5, color: Theme.of(context).colorScheme.onSurfaceVariant)),
              ],
            ),
          ),
        ),
      );
}
