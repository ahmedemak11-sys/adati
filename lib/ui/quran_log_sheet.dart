import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/database.dart';
import '../data/settings.dart';
import '../models/prayer.dart';
import '../services/app_events.dart';
import '../services/notifications.dart';
import '../services/quran.dart';
import 'theme.dart';

String juzLabel(int page) => 'الجزء ${arNum(juzOfPage(page))}';

/// تسجيل قراءة قرآن ليوم معين (النهارده أو يوم فات).
Future<void> showQuranLogSheet(
    BuildContext context, AppSettings s, DateTime date) async {
  final day = dayKey(date);
  final existing = (await AppDatabase.instance.quranFor(day))?.pages ?? 0;
  final remaining = (s.quranDailyPages - existing).clamp(0, quranPages);
  if (!context.mounted) return;
  final pageCtrl = TextEditingController();
  final result = await showModalBottomSheet<(String, int)>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) {
      final theme = Theme.of(ctx);
      return Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 24 + MediaQuery.of(ctx).viewInsets.bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('سجّل قراءتك',
                style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text(
              s.quranPosition == 0
                  ? 'هتبدأ من أول المصحف'
                  : 'آخر صفحة قريتها: ${arNum(s.quranPosition)} (${juzLabel(s.quranPosition)})',
              style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 16),
            if (remaining > 0) ...[
              FilledButton.icon(
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                onPressed: () => Navigator.pop(ctx, ('pages', remaining)),
                icon: const Icon(Icons.done_all_rounded),
                label: Text(existing == 0
                    ? 'قريت الورد كله (${arNum(remaining)} صفحة)'
                    : 'كمّلت الورد (${arNum(remaining)} صفحة فاضلة)'),
              ),
              const SizedBox(height: 16),
            ],
            const Text('أو قريت عدد تاني من الصفحات:',
                style: TextStyle(fontWeight: FontWeight.w700)),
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
            const Text('أو وصلت لحد صفحة رقم:', style: TextStyle(fontWeight: FontWeight.w700)),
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
                FilledButton.tonal(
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
            if (existing > 0) ...[
              const SizedBox(height: 12),
              TextButton.icon(
                onPressed: () => Navigator.pop(ctx, ('undo', 0)),
                icon: const Icon(Icons.undo_rounded),
                label: Text('امسح قراءة اليوم ده (${arNum(existing)} صفحة)'),
              ),
            ],
          ],
        ),
      );
    },
  );
  if (result == null) return;
  HapticFeedback.mediumImpact();
  final q = QuranService(s);
  final khatmasBefore = s.khatmas;
  switch (result.$1) {
    case 'pages':
      await q.readPages(date, result.$2);
    case 'until':
      await q.readUntil(date, result.$2);
    case 'undo':
      await q.undoDay(date);
  }
  AppEvents.changed();
  NotificationService.rescheduleAll(s);
  if (context.mounted && s.khatmas > khatmasBefore) {
    await showDialog<void>(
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

/// تغيير هدف القرآن اليومي ومكانك في المصحف ووقت التذكير.
Future<void> showQuranGoalSheet(BuildContext context, AppSettings s) async {
  var target = s.quranDailyPages;
  var reminder = s.quranReminder;
  var position = s.quranPosition;
  final posCtrl = TextEditingController(text: position == 0 ? '' : '$position');
  final saved = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheet) {
        final theme = Theme.of(ctx);
        final remaining = quranPages - position;
        return Padding(
          padding: EdgeInsets.fromLTRB(20, 0, 20, 24 + MediaQuery.of(ctx).viewInsets.bottom),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('وردك من القرآن',
                    style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(height: 16),
                const Text('١. هتقرا كام صفحة كل يوم؟',
                    style: TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    IconButton.filledTonal(
                      onPressed: target > 1 ? () => setSheet(() => target--) : null,
                      icon: const Icon(Icons.remove_rounded),
                    ),
                    Expanded(
                      child: Column(children: [
                        Text(arNum(target),
                            style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w800)),
                        Text(target == 20
                            ? 'صفحة (جزء كامل)'
                            : target % 20 == 0
                                ? 'صفحة (${arNum(target ~/ 20)} أجزاء)'
                                : target == 10
                                    ? 'صفحة (نص جزء)'
                                    : 'صفحة'),
                      ]),
                    ),
                    IconButton.filledTonal(
                      onPressed: target < 100 ? () => setSheet(() => target++) : null,
                      icon: const Icon(Icons.add_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: [
                  for (final n in [2, 5, 10, 20, 40])
                    ChoiceChip(
                      label: Text(n == 20 ? 'جزء' : n == 40 ? 'جزءين' : n == 10 ? 'نص جزء' : '${arNum(n)} صفحات'),
                      selected: target == n,
                      onSelected: (_) => setSheet(() => target = n),
                    ),
                ]),
                const SizedBox(height: 12),
                const Text('أو عاوز تختم في قد إيه؟', style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final d in [7, 15, 30, 60])
                    ActionChip(
                      label: Text(d == 30 ? 'شهر' : d == 60 ? 'شهرين' : '${arNum(d)} يوم'),
                      onPressed: () =>
                          setSheet(() => target = (remaining / d).ceil().clamp(1, 100)),
                    ),
                ]),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                      'بـ ${arNum(target)} صفحة في اليوم هتختم بعد حوالي ${arNum((remaining / target).ceil())} يوم',
                      style: TextStyle(color: theme.colorScheme.primary, fontWeight: FontWeight.w700)),
                ),
                const SizedBox(height: 20),
                const Text('٢. إنت واقف فين في المصحف؟',
                    style: TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text('اكتب رقم آخر صفحة قريتها، وسيبها فاضية لو هتبدأ من الفاتحة.',
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                const SizedBox(height: 8),
                TextField(
                  controller: posCtrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: InputDecoration(
                    hintText: 'رقم الصفحة (١ – ٦٠٤)',
                    suffixText: position == 0 ? null : juzLabel(position),
                  ),
                  onChanged: (v) => setSheet(
                      () => position = (int.tryParse(v) ?? 0).clamp(0, quranPages - 1)),
                ),
                const SizedBox(height: 12),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('٣. فكّرني كل يوم',
                      style: TextStyle(fontWeight: FontWeight.w800)),
                  subtitle: Text(AppSettings.parseTime(reminder) == null
                      ? 'مقفول'
                      : 'الساعة ${prettyTime(reminder)}، ولو خلصت قبلها مش هيفكرك'),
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
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text('احفظ'),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
  if (saved != true) return;
  await s.setQuranDailyPages(target);
  await s.setQuranReminder(reminder);
  if (position != s.quranPosition) await QuranService(s).setPosition(position);
  AppEvents.changed();
  NotificationService.rescheduleAll(s);
}

String prettyTime(String? hhmm) {
  final t = AppSettings.parseTime(hhmm);
  if (t == null) return hhmm ?? "";
  final h = t.$1 % 12 == 0 ? 12 : t.$1 % 12;
  return '${arNum(h)}:${arNum(t.$2.toString().padLeft(2, '0'))} ${t.$1 < 12 ? 'ص' : 'م'}';
}
