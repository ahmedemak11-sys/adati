import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'data/settings.dart';
import 'services/notifications.dart';
import 'ui/location_screen.dart';
import 'ui/today_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('ar');
  await NotificationService.init();
  final settings = await AppSettings.load();
  runApp(AdatiApp(settings: settings));
}

class AdatiApp extends StatelessWidget {
  const AdatiApp({super.key, required this.settings});
  final AppSettings settings;

  ThemeData _theme(Brightness b) => ThemeData(
        colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xFF1B7F5B), brightness: b),
        useMaterial3: true,
      );

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'عادتي',
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: _theme(Brightness.light),
      darkTheme: _theme(Brightness.dark),
      themeMode: ThemeMode.system,
      home: settings.hasLocation
          ? TodayScreen(settings: settings)
          : LocationScreen(settings: settings, firstRun: true),
    );
  }
}
