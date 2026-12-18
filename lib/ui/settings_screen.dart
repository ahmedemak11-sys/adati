import 'package:material_ui/material_ui.dart';

import '../data/settings.dart';
import '../services/notifications.dart';
import '../services/updates.dart';
import 'location_screen.dart';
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

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(_changed);
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('الإعدادات')),
        body: ListView(
          children: [
            ListTile(
              leading: const Icon(Icons.place_outlined),
              title: const Text('الموقع'),
              subtitle: Text(s.locationName),
              trailing: const Icon(Icons.chevron_left),
              onTap: () async {
                final ok = await Navigator.of(context).push<bool>(MaterialPageRoute(
                    builder: (_) => LocationScreen(settings: s)));
                if (ok == true) setState(() => _changed = true);
              },
            ),
            const ListTile(
              leading: Icon(Icons.calculate_outlined),
              title: Text('طريقة الحساب'),
              subtitle: Text('الهيئة المصرية العامة للمساحة'),
            ),
            const Divider(),
            SwitchListTile(
              secondary: const Icon(Icons.notifications_active_outlined),
              title: const Text('تنبيه دخول وقت الصلاة'),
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
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('قبل خروج الوقت بـ'),
                    const SizedBox(height: 8),
                    SegmentedButton<int>(
                      segments: const [
                        ButtonSegment(value: 15, label: Text('15 د')),
                        ButtonSegment(value: 30, label: Text('30 د')),
                        ButtonSegment(value: 45, label: Text('45 د')),
                        ButtonSegment(value: 60, label: Text('ساعة')),
                      ],
                      selected: {s.reminderMinutes},
                      onSelectionChanged: (v) =>
                          _apply(() => s.setReminderMinutes(v.first)),
                    ),
                  ],
                ),
              ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.verified_user_outlined),
              title: const Text('أذونات التنبيهات'),
              subtitle: const Text('لو التنبيهات مش بتوصل في وقتها بالظبط'),
              onTap: () async {
                await NotificationService.requestPermissions();
                await NotificationService.rescheduleAll(s);
              },
            ),
            const Divider(),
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
          ],
        ),
      ),
    );
  }
}
