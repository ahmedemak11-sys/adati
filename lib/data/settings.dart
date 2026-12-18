import 'package:shared_preferences/shared_preferences.dart';

/// إعدادات المستخدم.
class AppSettings {
  AppSettings(this._prefs);
  final SharedPreferences _prefs;

  static Future<AppSettings> load() async =>
      AppSettings(await SharedPreferences.getInstance());

  SharedPreferences get prefs => _prefs;

  // ── الموقع ──
  bool get hasLocation => _prefs.containsKey('lat') && _prefs.containsKey('lng');
  double get latitude => _prefs.getDouble('lat') ?? 30.0444;
  double get longitude => _prefs.getDouble('lng') ?? 31.2357;
  String get locationName => _prefs.getString('locationName') ?? 'القاهرة';

  Future<void> setLocation(double lat, double lng, String name) async {
    await _prefs.setDouble('lat', lat);
    await _prefs.setDouble('lng', lng);
    await _prefs.setString('locationName', name);
  }

  // ── تنبيهات الصلاة ──
  bool get adhanEnabled => _prefs.getBool('adhanEnabled') ?? true;
  Future<void> setAdhanEnabled(bool v) => _prefs.setBool('adhanEnabled', v);

  bool get reminderEnabled => _prefs.getBool('reminderEnabled') ?? true;
  Future<void> setReminderEnabled(bool v) => _prefs.setBool('reminderEnabled', v);

  int get reminderMinutes => _prefs.getInt('reminderMinutes') ?? 30;
  Future<void> setReminderMinutes(int v) => _prefs.setInt('reminderMinutes', v);

  // ── تنبيهات الأذكار ──
  /// أذكار الصباح بعد الفجر بكام دقيقة.
  bool get morningAzkarEnabled => _prefs.getBool('morningAzkarEnabled') ?? true;
  Future<void> setMorningAzkarEnabled(bool v) => _prefs.setBool('morningAzkarEnabled', v);
  int get morningAzkarOffset => _prefs.getInt('morningAzkarOffset') ?? 20;
  Future<void> setMorningAzkarOffset(int v) => _prefs.setInt('morningAzkarOffset', v);

  /// أذكار المساء بعد العصر بكام دقيقة.
  bool get eveningAzkarEnabled => _prefs.getBool('eveningAzkarEnabled') ?? true;
  Future<void> setEveningAzkarEnabled(bool v) => _prefs.setBool('eveningAzkarEnabled', v);
  int get eveningAzkarOffset => _prefs.getInt('eveningAzkarOffset') ?? 20;
  Future<void> setEveningAzkarOffset(int v) => _prefs.setInt('eveningAzkarOffset', v);

  /// تذكير الورد الشخصي "HH:mm" أو null لو مقفول.
  String? get wirdReminder =>
      _prefs.containsKey('wirdReminder') ? _prefs.getString('wirdReminder') : '21:00';
  Future<void> setWirdReminder(String? v) =>
      v == null ? _prefs.setString('wirdReminder', '') : _prefs.setString('wirdReminder', v);

  // ── القرآن ──
  /// الهدف اليومي بالصفحات (20 صفحة = جزء تقريبًا).
  int get quranDailyPages => _prefs.getInt('quranDailyPages') ?? 20;
  Future<void> setQuranDailyPages(int v) => _prefs.setInt('quranDailyPages', v);

  /// آخر صفحة وصلتلها في الختمة الحالية (0 = لسه ما بدأتش).
  int get quranPosition => _prefs.getInt('quranPosition') ?? 0;
  Future<void> setQuranPosition(int v) => _prefs.setInt('quranPosition', v);

  /// عدد الختمات اللي خلصت.
  int get khatmas => _prefs.getInt('khatmas') ?? 0;
  Future<void> setKhatmas(int v) => _prefs.setInt('khatmas', v);

  String? get quranReminder =>
      _prefs.containsKey('quranReminder') ? _prefs.getString('quranReminder') : '20:00';
  Future<void> setQuranReminder(String? v) => _prefs.setString('quranReminder', v ?? '');

  // ── ملخص آخر اليوم ──
  String? get summaryTime =>
      _prefs.containsKey('summaryTime') ? _prefs.getString('summaryTime') : '22:00';
  Future<void> setSummaryTime(String? v) => _prefs.setString('summaryTime', v ?? '');

  /// يحوّل "HH:mm" لساعة ودقيقة، أو null لو فاضي.
  static (int, int)? parseTime(String? s) {
    if (s == null || s.isEmpty) return null;
    final parts = s.split(':');
    if (parts.length != 2) return null;
    final h = int.tryParse(parts[0]), m = int.tryParse(parts[1]);
    if (h == null || m == null) return null;
    return (h, m);
  }

  static String formatTime(int h, int m) =>
      '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';
}
