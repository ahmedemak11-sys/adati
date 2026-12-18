import 'package:material_ui/material_ui.dart';

import '../data/settings.dart';
import '../services/app_events.dart';
import 'azkar_screen.dart';
import 'prayer_screen.dart';
import 'progress_screen.dart';
import 'quran_screen.dart';
import 'today_screen.dart';

/// الهيكل الرئيسي: 5 تبويبات في شريط سفلي.
class HomeShell extends StatelessWidget {
  const HomeShell({super.key, required this.settings});
  final AppSettings settings;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: AppEvents.tab,
      builder: (context, tab, _) => Scaffold(
        body: IndexedStack(
          index: tab,
          children: [
            TodayScreen(settings: settings),
            PrayerScreen(settings: settings),
            AzkarScreen(settings: settings),
            QuranScreen(settings: settings),
            ProgressScreen(settings: settings),
          ],
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: tab,
          onDestinationSelected: (i) => AppEvents.tab.value = i,
          destinations: const [
            NavigationDestination(
                icon: Icon(Icons.wb_sunny_outlined),
                selectedIcon: Icon(Icons.wb_sunny),
                label: 'يومي'),
            NavigationDestination(
                icon: Icon(Icons.mosque_outlined),
                selectedIcon: Icon(Icons.mosque),
                label: 'الصلاة'),
            NavigationDestination(
                icon: Icon(Icons.auto_awesome_outlined),
                selectedIcon: Icon(Icons.auto_awesome),
                label: 'الأذكار'),
            NavigationDestination(
                icon: Icon(Icons.menu_book_outlined),
                selectedIcon: Icon(Icons.menu_book),
                label: 'القرآن'),
            NavigationDestination(
                icon: Icon(Icons.insights_outlined),
                selectedIcon: Icon(Icons.insights),
                label: 'تقدمي'),
          ],
        ),
      ),
    );
  }
}
