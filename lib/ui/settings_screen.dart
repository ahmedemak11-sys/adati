import 'package:material_ui/material_ui.dart';

import '../data/settings.dart';
import '../services/backup.dart';
import '../services/notifications.dart';
import '../services/updates.dart';
import 'location_screen.dart';
import 'theme.dart';
import 'update_dialog.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, required this.settings});
  final AppSettings settings;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _changed = false;

  AppSettings get s => widget.settings;

  Future<void> _apply(Future<void> Function() change) async {
    await change();
    _changed = true;
    setState(() {});
    await NotificationService.rescheduleAll(s);
  }

  Future<String?> _pickTime(String? current, {int defHour = 21}) async {
    final t = AppSettings.parseTime(current);
    final picked = await showTimePicker(
        context: context,
        initialTime: TimeOfDay(hour: t?.$1 ?? defHour, minute: t?.$2 ?? 0));
    return picked == null ? null : AppSettings.formatTime(picked.hour, picked.minute);
  }

  Widget _timeTile({
    required IconData icon,
    required String title,
    required String? value,
    required int defHour,
    required Future<void> Function(String?) save,
  }) {
    final on = AppSettings.parseTime(value) != null;
    return SwitchListTile(
      secondary: Icon(icon),
      title: Text(title),
      subtitle: Text(on ? 'الساعة $value' : 'مقفول'),
      value: on,
      onChanged: (v) async {
        if (!v) return _apply(() => save(''));
        final t = await _pickTime(value, defHour: defHour);
        if (t != null) await _apply(() => save(t));
      },
    );
  }

  Widget _offsetTile(String label, int value, Future<void> Function(int) save) => Padding(
        padding: const EdgeInsets.fromLTRB(72, 0, 16, 8),
        child: Row(
          children: [
            Expanded(child: Text(label, style: Theme.of(context).textTheme.bodySmall)),
            DropdownButton<int>(
              value: value,
              underline: const SizedBox(),
              items: [
                for (final m in [0, 10, 20, 30, 45, 60])
                  DropdownMenuItem(value: m, child: Text(m == 0 ? 'مع الأذان' : '${arNum(m)} دقيقة')),
              ],
              onChanged: (v) => v == null ? null : _apply(() => save(v)),
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget header(String t) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 6),
          child: Text(t,
              style: TextStyle(
                  color: theme.colorScheme.primary, fontWeight: FontWeight.w800)),
        );
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(_changed);
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('الإعدادات')),
        body: ListView(
          padding: const EdgeInsets.only(bottom: 32),
          children: [
            header('الموقع والمواقيت'),
            ListTile(
              leading: const Icon(Icons.place_outlined),
              title: const Text('الموقع'),
              subtitle: Text(s.locationName),
              trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 16),
              onTap: () async {
                final ok = await Navigator.of(context).push<bool>(
                    MaterialPageRoute(builder: (_) => LocationScreen(settings: s)));
                if (ok == true) setState(() => _changed = true);
              },
            ),
            const ListTile(
              leading: Icon(Icons.calculate_outlined),
              title: Text('طريقة الحساب'),
              subtitle: Text('الهيئة المصرية العامة للمساحة'),
            ),
            header('تنبيهات الصلاة'),
            SwitchListTile(
              secondary: const Icon(Icons.notifications_active_outlined),
              title: const Text('تنبيه دخول الوقت'),
              subtitle: const Text('فيه زرار "صليت" تسجّل منه على طول'),
              value: s.adhanEnabled,
              onChanged: (v) => _apply(() => s.setAdhanEnabled(v)),
            ),
            SwitchListTile(
              secondary: const Icon(Icons.alarm),
              title: const Text('تذكير قبل خروج الوقت'),
              subtitle: const Text('لو الصلاة لسه ما اتسجلتش'),
              value: s.reminderEnabled,
              onChanged: (v) => _apply(() => s.setReminderEnabled(v)),
            ),
            if (s.reminderEnabled)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: SegmentedButton<int>(
                  segments: const [
                    ButtonSegment(value: 15, label: Text('١٥ د')),
                    ButtonSegment(value: 30, label: Text('٣٠ د')),
                    ButtonSegment(value: 45, label: Text('٤٥ د')),
                    ButtonSegment(value: 60, label: Text('ساعة')),
                  ],
                  selected: {s.reminderMinutes},
                  onSelectionChanged: (v) => _apply(() => s.setReminderMinutes(v.first)),
                ),
              ),
            header('الأذكار والورد'),
            SwitchListTile(
              secondary: const Icon(Icons.wb_sunny_outlined),
              title: const Text('تذكير أذكار الصباح'),
              value: s.morningAzkarEnabled,
              onChanged: (v) => _apply(() => s.setMorningAzkarEnabled(v)),
            ),
            if (s.morningAzkarEnabled)
              _offsetTile('بعد الفجر بـ', s.morningAzkarOffset, s.setMorningAzkarOffset),
            SwitchListTile(
              secondary: const Icon(Icons.nights_stay_outlined),
              title: const Text('تذكير أذكار المساء'),
              value: s.eveningAzkarEnabled,
              onChanged: (v) => _apply(() => s.setEveningAzkarEnabled(v)),
            ),
            if (s.eveningAzkarEnabled)
              _offsetTile('بعد العصر بـ', s.eveningAzkarOffset, s.setEveningAzkarOffset),
            _timeTile(
              icon: Icons.blur_circular_rounded,
              title: 'تذكير وردي اليومي',
              value: s.wirdReminder,
              defHour: 21,
              save: s.setWirdReminder,
            ),
            _timeTile(
              icon: Icons.menu_book_outlined,
              title: 'تذكير ورد القرآن',
              value: s.quranReminder,
              defHour: 20,
              save: s.setQuranReminder,
            ),
            _timeTile(
              icon: Icons.summarize_outlined,
              title: 'ملخص آخر اليوم',
              value: s.summaryTime,
              defHour: 22,
              save: s.setSummaryTime,
            ),
            ListTile(
              leading: const Icon(Icons.verified_user_outlined),
              title: const Text('أذونات التنبيهات'),
              subtitle: const Text('لو التنبيهات مش بتوصل في وقتها بالظبط'),
              onTap: () async {
                await NotificationService.requestPermissions();
                await NotificationService.rescheduleAll(s);
              },
            ),
            header('بياناتك'),
            ListTile(
              leading: const Icon(Icons.upload_file_outlined),
              title: const Text('اعمل نسخة احتياطية'),
              subtitle: const Text('احفظها على Drive أو ابعتها لنفسك'),
              onTap: () => BackupService(s).export(),
            ),
            ListTile(
              leading: const Icon(Icons.restore_page_outlined),
              title: const Text('رجّع من نسخة احتياطية'),
              subtitle: const Text('هتستبدل البيانات الحالية'),
              onTap: () async {
                final messenger = ScaffoldMessenger.of(context);
                try {
                  final ok = await BackupService(s).import();
                  if (ok) {
                    _changed = true;
                    setState(() {});
                    messenger.showSnackBar(
                        const SnackBar(content: Text('رجعت بياناتك بنجاح')));
                  }
                } catch (e) {
                  messenger.showSnackBar(SnackBar(
                      content: Text(e is FormatException
                          ? e.message
                          : 'معرفتش أقرأ الملف ده')));
                }
              },
            ),
            header('عن التطبيق'),
            FutureBuilder<String>(
              future: UpdateService.currentVersion(),
              builder: (context, snap) => ListTile(
                leading: const Icon(Icons.system_update_outlined),
                title: const Text('فحص التحديثات'),
                subtitle: Text('النسخة الحالية ${snap.data ?? ''}'),
                onTap: () async {
                  final messenger = ScaffoldMessenger.of(context);
                  messenger.showSnackBar(
                      const SnackBar(content: Text('بدوّر على تحديث...')));
                  final u = await UpdateService.check(force: true);
                  if (!context.mounted) return;
                  messenger.hideCurrentSnackBar();
                  if (u != null) {
                    await showUpdateDialog(context, u);
                  } else {
                    messenger.showSnackBar(const SnackBar(
                        content: Text('عندك آخر نسخة، أو مفيش نت دلوقتي')));
                  }
                },
              ),
            ),
            const ListTile(
              leading: Icon(Icons.info_outline),
              title: Text('مصدر الأذكار'),
              subtitle: Text('كتاب حصن المسلم، لسعيد بن علي بن وهف القحطاني'),
            ),
          ],
        ),
      ),
    );
  }
}
