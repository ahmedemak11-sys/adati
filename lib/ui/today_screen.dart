import 'dart:async';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../data/database.dart';
import '../data/settings.dart';
import '../models/prayer.dart';
import '../services/notifications.dart';
import '../services/prayer_times.dart';
import '../services/updates.dart';
import 'settings_screen.dart';
import 'update_dialog.dart';

/// الشاشة الرئيسية "يومي": الصلاة الجاية وتسجيل الصلوات الخمس.
class TodayScreen extends StatefulWidget {
  const TodayScreen({super.key, required this.settings});
  final AppSettings settings;

  @override
  State<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends State<TodayScreen> with WidgetsBindingObserver {
  late PrayerTimesService _times;
  Map<Prayer, PrayerStatus> _statuses = {};
  bool _yesterday = false;
  DateTime _now = DateTime.now();
  Timer? _ticker;
  AppUpdate? _update;

  final _timeFmt = DateFormat('h:mm a', 'ar');

  DateTime get _day {
    final d = DateTime(_now.year, _now.month, _now.day);
    return _yesterday ? d.subtract(const Duration(days: 1)) : d;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _times = PrayerTimesService(widget.settings.latitude, widget.settings.longitude);
    NotificationService.onPrayerLogged = _load;
    _ticker = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
    _load();
    NotificationService.rescheduleAll(widget.settings);
    _checkUpdate();
  }

  Future<void> _checkUpdate() async {
    final u = await UpdateService.check();
    if (mounted) setState(() => _update = u);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker?.cancel();
    NotificationService.onPrayerLogged = null;
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // ممكن يكون سجّل من التنبيه والتطبيق في الخلفية.
    if (state == AppLifecycleState.resumed) {
      _now = DateTime.now();
      _load();
      NotificationService.rescheduleAll(widget.settings);
      _checkUpdate();
    }
  }

  Future<void> _load() async {
    final s = await AppDatabase.instance.statusesForDay(dayKey(_day));
    if (mounted) setState(() => _statuses = s);
  }

  Future<void> _setStatus(Prayer p, PrayerStatus? status) async {
    final key = dayKey(_day);
    if (status == null) {
      await AppDatabase.instance.clearPrayerStatus(key, p);
      await NotificationService.rescheduleAll(widget.settings);
    } else {
      await AppDatabase.instance.setPrayerStatus(key, p, status);
      await NotificationService.cancelReminder(key, p);
    }
    await _load();
  }

  /// ضغطة سريعة: لو لسه في الوقت تبقى "في وقتها"، لو الوقت خلص تبقى "قضاء".
  Future<void> _quickMark(PrayerWindow w) async {
    if (_statuses.containsKey(w.prayer)) {
      await _openSheet(w);
      return;
    }
    final status = DateTime.now().isBefore(w.end) ? PrayerStatus.onTime : PrayerStatus.qada;
    await _setStatus(w.prayer, status);
  }

  Future<void> _openSheet(PrayerWindow w) async {
    final current = _statuses[w.prayer];
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text('صلاة ${w.prayer.arabicName}',
                  style: Theme.of(ctx).textTheme.titleLarge),
            ),
            for (final s in PrayerStatus.values)
              ListTile(
                leading: Icon(_iconFor(s), color: _colorFor(ctx, s)),
                title: Text(s.arabicName),
                trailing: current == s ? const Icon(Icons.check) : null,
                onTap: () {
                  Navigator.pop(ctx);
                  _setStatus(w.prayer, s);
                },
              ),
            if (current != null)
              ListTile(
                leading: const Icon(Icons.undo),
                title: const Text('امسح التسجيل'),
                onTap: () {
                  Navigator.pop(ctx);
                  _setStatus(w.prayer, null);
                },
              ),
          ],
        ),
      ),
    );
  }

  IconData _iconFor(PrayerStatus s) => switch (s) {
        PrayerStatus.onTime => Icons.check_circle,
        PrayerStatus.late => Icons.schedule,
        PrayerStatus.qada => Icons.replay_circle_filled,
        PrayerStatus.missed => Icons.cancel,
      };

  Color _colorFor(BuildContext context, PrayerStatus s) {
    final scheme = Theme.of(context).colorScheme;
    return switch (s) {
      PrayerStatus.onTime => const Color(0xFF1B9E5A),
      PrayerStatus.late => const Color(0xFFE0A100),
      PrayerStatus.qada => scheme.tertiary,
      PrayerStatus.missed => scheme.error,
    };
  }

  String _countdown(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes.remainder(60);
    if (h == 0) return '$m دقيقة';
    return '$h ساعة و$m دقيقة';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final windows = _times.windowsFor(_day);
    final next = _times.nextPrayer(_now);
    final current = _times.currentPrayer(_now);
    final done = _statuses.values.where((s) => s.isPrayed).length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('يومي'),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            tooltip: 'الإعدادات',
            onPressed: () async {
              final changed = await Navigator.of(context).push<bool>(
                  MaterialPageRoute(
                      builder: (_) => SettingsScreen(settings: widget.settings)));
              if (changed == true) {
                setState(() => _times = PrayerTimesService(
                    widget.settings.latitude, widget.settings.longitude));
              }
            },
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (_update != null) UpdateBanner(update: _update!),
            Card(
              color: theme.colorScheme.primaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('الصلاة الجاية', style: theme.textTheme.labelLarge),
                          const SizedBox(height: 4),
                          Text('${next.prayer.arabicName}  ${_timeFmt.format(next.start)}',
                              style: theme.textTheme.headlineSmall
                                  ?.copyWith(fontWeight: FontWeight.bold)),
                          const SizedBox(height: 4),
                          Text('بعد ${_countdown(next.start.difference(_now))}'),
                          const SizedBox(height: 8),
                          Row(children: [
                            const Icon(Icons.place_outlined, size: 16),
                            const SizedBox(width: 4),
                            Text(widget.settings.locationName,
                                style: theme.textTheme.bodySmall),
                          ]),
                        ],
                      ),
                    ),
                    SizedBox(
                      width: 72,
                      height: 72,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          SizedBox.expand(
                            child: CircularProgressIndicator(
                              value: done / 5,
                              strokeWidth: 7,
                              backgroundColor:
                                  theme.colorScheme.onPrimaryContainer.withValues(alpha: 0.15),
                            ),
                          ),
                          Text('$done/5',
                              style: theme.textTheme.titleMedium
                                  ?.copyWith(fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('النهارده')),
                ButtonSegment(value: true, label: Text('امبارح')),
              ],
              selected: {_yesterday},
              onSelectionChanged: (v) {
                setState(() => _yesterday = v.first);
                _load();
              },
            ),
            const SizedBox(height: 12),
            for (final w in windows) _prayerTile(context, w, current),
            const SizedBox(height: 16),
            Text(
              'اضغط على الصلاة عشان تسجّلها، أو اضغط مطولًا عشان تختار حالتها.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }

  Widget _prayerTile(BuildContext context, PrayerWindow w, PrayerWindow? current) {
    final theme = Theme.of(context);
    final status = _statuses[w.prayer];
    final started = !w.start.isAfter(_now);
    final isCurrent = !_yesterday && current?.prayer == w.prayer;
    final overdue = status == null && started && !w.end.isAfter(_now);

    Widget trailing;
    if (status != null) {
      trailing = Chip(
        avatar: Icon(_iconFor(status), color: _colorFor(context, status), size: 18),
        label: Text(status.arabicName),
      );
    } else if (!started) {
      trailing = Text('لسه', style: theme.textTheme.bodySmall);
    } else {
      trailing = FilledButton.tonal(
        onPressed: () => _quickMark(w),
        child: const Text('صليت'),
      );
    }

    return Card(
      shape: isCurrent
          ? RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: theme.colorScheme.primary, width: 2))
          : null,
      child: ListTile(
        enabled: started,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        title: Text(w.prayer.arabicName,
            style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
        subtitle: Text(
          overdue
              ? '${_timeFmt.format(w.start)} · الوقت خلص ولسه ما اتسجلتش'
              : isCurrent
                  ? '${_timeFmt.format(w.start)} · الوقت داخل، فاضل ${_countdown(w.end.difference(_now))}'
                  : _timeFmt.format(w.start),
          style: overdue ? TextStyle(color: theme.colorScheme.error) : null,
        ),
        trailing: trailing,
        onTap: started ? () => _quickMark(w) : null,
        onLongPress: started ? () => _openSheet(w) : null,
      ),
    );
  }
}
