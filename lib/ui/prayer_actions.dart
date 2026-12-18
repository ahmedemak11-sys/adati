import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/database.dart';
import '../data/settings.dart';
import '../models/prayer.dart';
import '../services/app_events.dart';
import '../services/notifications.dart';
import '../services/prayer_times.dart';
import 'theme.dart';

IconData prayerStatusIcon(PrayerStatus s) => switch (s) {
      PrayerStatus.onTime => Icons.check_circle_rounded,
      PrayerStatus.late => Icons.schedule_rounded,
      PrayerStatus.qada => Icons.replay_circle_filled_rounded,
      PrayerStatus.missed => Icons.cancel_rounded,
    };

Color prayerStatusColor(PrayerStatus s) => switch (s) {
      PrayerStatus.onTime => AppColors.onTime,
      PrayerStatus.late => AppColors.late,
      PrayerStatus.qada => AppColors.qada,
      PrayerStatus.missed => AppColors.missed,
    };

IconData prayerIcon(Prayer p) => switch (p) {
      Prayer.fajr => Icons.wb_twilight_rounded,
      Prayer.dhuhr => Icons.wb_sunny_rounded,
      Prayer.asr => Icons.sunny_snowing,
      Prayer.maghrib => Icons.nights_stay_outlined,
      Prayer.isha => Icons.dark_mode_rounded,
    };

/// تسجيل حالة صلاة وتحديث التنبيهات والشاشات.
Future<void> setPrayerStatus(AppSettings settings, String day, Prayer p,
    PrayerStatus? status) async {
  if (status == null) {
    await AppDatabase.instance.clearPrayerStatus(day, p);
  } else {
    await AppDatabase.instance.setPrayerStatus(day, p, status);
    await NotificationService.cancelReminder(day, p);
  }
  AppEvents.changed();
  NotificationService.rescheduleAll(settings);
}

/// ضغطة سريعة: في الوقت = "في وقتها"، بعد خروج الوقت = "قضاء".
Future<void> quickMarkPrayer(BuildContext context, AppSettings settings,
    String day, PrayerWindow w, PrayerStatus? current) async {
  if (current != null) {
    await showPrayerSheet(context, settings, day, w, current);
    return;
  }
  HapticFeedback.mediumImpact();
  final status = DateTime.now().isBefore(w.end) ? PrayerStatus.onTime : PrayerStatus.qada;
  await setPrayerStatus(settings, day, w.prayer, status);
}

Future<void> showPrayerSheet(BuildContext context, AppSettings settings,
    String day, PrayerWindow w, PrayerStatus? current) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('صلاة ${w.prayer.arabicName}',
                style: Theme.of(ctx)
                    .textTheme
                    .titleLarge
                    ?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 16),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              alignment: WrapAlignment.center,
              children: [
                for (final s in PrayerStatus.values)
                  _StatusOption(
                    status: s,
                    selected: current == s,
                    onTap: () {
                      Navigator.pop(ctx);
                      HapticFeedback.selectionClick();
                      setPrayerStatus(settings, day, w.prayer, s);
                    },
                  ),
              ],
            ),
            if (current != null) ...[
              const SizedBox(height: 12),
              TextButton.icon(
                onPressed: () {
                  Navigator.pop(ctx);
                  setPrayerStatus(settings, day, w.prayer, null);
                },
                icon: const Icon(Icons.undo_rounded),
                label: const Text('امسح التسجيل'),
              ),
            ],
          ],
        ),
      ),
    ),
  );
}

class _StatusOption extends StatelessWidget {
  const _StatusOption(
      {required this.status, required this.selected, required this.onTap});
  final PrayerStatus status;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = prayerStatusColor(status);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: 150,
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
        decoration: BoxDecoration(
          color: c.withValues(alpha: selected ? 0.22 : 0.10),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: selected ? c : Colors.transparent, width: 2),
        ),
        child: Row(
          children: [
            Icon(prayerStatusIcon(status), color: c),
            const SizedBox(width: 8),
            Text(status.arabicName,
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
          ],
        ),
      ),
    );
  }
}
