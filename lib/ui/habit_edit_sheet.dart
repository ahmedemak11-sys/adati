import 'package:material_ui/material_ui.dart';

import '../data/database.dart';
import '../data/settings.dart';
import '../models/entities.dart';
import '../services/app_events.dart';
import '../services/notifications.dart';
import 'theme.dart';

class HabitPreset {
  const HabitPreset(this.name, this.icon,
      {this.kind = HabitKind.check,
      this.target = 1,
      this.unit = '',
      this.weekdays = const {1, 2, 3, 4, 5, 6, 7}});
  final String name, icon, unit;
  final HabitKind kind;
  final int target;
  final Set<int> weekdays;
}

const habitPresets = <HabitPreset>[
  HabitPreset('صدقة يومية', 'charity'),
  HabitPreset('صيام الاثنين والخميس', 'fasting', weekdays: {1, 4}),
  HabitPreset('قيام الليل', 'qiyam', kind: HabitKind.count, target: 2, unit: 'ركعة'),
  HabitPreset('بر الوالدين', 'parents'),
  HabitPreset('صلاة الضحى', 'mosque'),
  HabitPreset('السنن الرواتب', 'mosque', kind: HabitKind.count, target: 12, unit: 'ركعة'),
];

const _weekdayNames = {
  6: 'السبت',
  7: 'الأحد',
  1: 'الاثنين',
  2: 'الثلاثاء',
  3: 'الأربعاء',
  4: 'الخميس',
  5: 'الجمعة',
};

/// إضافة أو تعديل عادة.
Future<void> showHabitEditor(BuildContext context, AppSettings settings,
    {Habit? habit}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _HabitEditor(settings: settings, habit: habit),
  );
}

class _HabitEditor extends StatefulWidget {
  const _HabitEditor({required this.settings, this.habit});
  final AppSettings settings;
  final Habit? habit;

  @override
  State<_HabitEditor> createState() => _HabitEditorState();
}

class _HabitEditorState extends State<_HabitEditor> {
  late final TextEditingController _name;
  late final TextEditingController _unit;
  late String _icon;
  late HabitKind _kind;
  late int _target;
  late Set<int> _days;
  String? _reminder;

  bool get _isNew => widget.habit?.id == null;

  @override
  void initState() {
    super.initState();
    final h = widget.habit;
    _name = TextEditingController(text: h?.name ?? '');
    _unit = TextEditingController(text: h?.unit ?? '');
    _icon = h?.icon ?? 'star';
    _kind = h?.kind ?? HabitKind.check;
    _target = h?.target ?? 1;
    _days = {...(h?.weekdays ?? const {1, 2, 3, 4, 5, 6, 7})};
    _reminder = h?.reminder;
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty || _days.isEmpty) return;
    final h = widget.habit ?? Habit(name: name);
    h
      ..name = name
      ..icon = _icon
      ..kind = _kind
      ..target = _kind == HabitKind.check ? 1 : _target.clamp(1, 100000)
      ..unit = _unit.text.trim()
      ..weekdays = _days
      ..reminder = _reminder;
    await AppDatabase.instance.saveHabit(h);
    AppEvents.changed();
    NotificationService.rescheduleAll(widget.settings);
    if (mounted) Navigator.pop(context);
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('مسح العادة؟'),
        content: Text('هتتمسح "${widget.habit!.name}" وكل سجلها.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('لأ')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true), child: const Text('امسح')),
        ],
      ),
    );
    if (ok != true) return;
    await AppDatabase.instance.deleteHabit(widget.habit!.id!);
    AppEvents.changed();
    NotificationService.rescheduleAll(widget.settings);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(_isNew ? 'عادة جديدة' : 'تعديل العادة',
                style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 16),
            TextField(
              controller: _name,
              autofocus: _isNew && _name.text.isEmpty,
              decoration: const InputDecoration(labelText: 'اسم العادة', hintText: 'مثلًا: صدقة يومية'),
            ),
            const SizedBox(height: 16),
            const Text('الأيقونة', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final e in habitIcons.entries)
                  GestureDetector(
                    onTap: () => setState(() => _icon = e.key),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                            color: _icon == e.key ? e.value.$2 : Colors.transparent,
                            width: 2),
                      ),
                      child: IconBadge(e.value.$1, color: e.value.$2, size: 40),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            SegmentedButton<HabitKind>(
              segments: const [
                ButtonSegment(
                    value: HabitKind.check,
                    label: Text('عملتها ولا لأ'),
                    icon: Icon(Icons.check_circle_outline)),
                ButtonSegment(
                    value: HabitKind.count,
                    label: Text('بعدد'),
                    icon: Icon(Icons.pin_outlined)),
              ],
              selected: {_kind},
              onSelectionChanged: (v) => setState(() => _kind = v.first),
            ),
            if (_kind == HabitKind.count) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  const Text('الهدف'),
                  IconButton(
                      onPressed: _target > 1 ? () => setState(() => _target--) : null,
                      icon: const Icon(Icons.remove_circle_outline)),
                  Text(arNum(_target),
                      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                  IconButton(
                      onPressed: () => setState(() => _target++),
                      icon: const Icon(Icons.add_circle_outline)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _unit,
                      decoration: const InputDecoration(hintText: 'الوحدة (ركعة، جنيه...)'),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 16),
            const Text('الأيام', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final e in _weekdayNames.entries)
                  FilterChip(
                    label: Text(e.value),
                    selected: _days.contains(e.key),
                    onSelected: (v) => setState(() => v ? _days.add(e.key) : _days.remove(e.key)),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('تذكير'),
              subtitle: Text(_reminder == null ? 'من غير تذكير' : 'الساعة ${_reminder!}'),
              value: _reminder != null,
              onChanged: (v) async {
                if (!v) return setState(() => _reminder = null);
                final t = await showTimePicker(
                    context: context, initialTime: const TimeOfDay(hour: 9, minute: 0));
                if (t != null) {
                  setState(() => _reminder = AppSettings.formatTime(t.hour, t.minute));
                }
              },
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _save,
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
              child: Text(_isNew ? 'ضيف العادة' : 'احفظ'),
            ),
            if (!_isNew)
              TextButton.icon(
                onPressed: _delete,
                icon: Icon(Icons.delete_outline, color: theme.colorScheme.error),
                label: Text('امسح العادة', style: TextStyle(color: theme.colorScheme.error)),
              ),
          ],
        ),
      ),
    );
  }
}
