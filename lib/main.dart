import 'package:hijri/hijri_calendar.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'data/database.dart';
import 'data/settings.dart';
import 'services/notifications.dart';
import 'ui/home_shell.dart';
import 'ui/location_screen.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('ar');
  HijriCalendar.setLocal('ar');
  await AppDatabase.instance.db; // ترحيل القاعدة وإضافة الأذكار أول مرة.
  await NotificationService.init();
  await NotificationService.handleLaunch();
  final settings = await AppSettings.load();
  runApp(AdatiApp(settings: settings));
}

class AdatiApp extends StatelessWidget {
  const AdatiApp({super.key, required this.settings});
  final AppSettings settings;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'عادتي',
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      themeMode: ThemeMode.system,
      home: settings.hasLocation
          ? HomeShell(settings: settings)
          : LocationScreen(settings: settings, firstRun: true),
    );
  }
}
