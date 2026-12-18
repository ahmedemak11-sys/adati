import 'package:shared_preferences/shared_preferences.dart';

/// إعدادات المستخدم: الموقع والتنبيهات.
class AppSettings {
  AppSettings(this._prefs);
  final SharedPreferences _prefs;

  static Future<AppSettings> load() async =>
      AppSettings(await SharedPreferences.getInstance());

  bool get hasLocation => _prefs.containsKey('lat') && _prefs.containsKey('lng');
  double get latitude => _prefs.getDouble('lat') ?? 30.0444;
  double get longitude => _prefs.getDouble('lng') ?? 31.2357;
  String get locationName => _prefs.getString('locationName') ?? 'القاهرة';

  Future<void> setLocation(double lat, double lng, String name) async {
    await _prefs.setDouble('lat', lat);
    await _prefs.setDouble('lng', lng);
    await _prefs.setString('locationName', name);
  }

  /// تنبيه دخول وقت الصلاة.
  bool get adhanEnabled => _prefs.getBool('adhanEnabled') ?? true;
  Future<void> setAdhanEnabled(bool v) => _prefs.setBool('adhanEnabled', v);

  /// تذكير قبل خروج الوقت لو الصلاة لسه ما اتسجلتش.
  bool get reminderEnabled => _prefs.getBool('reminderEnabled') ?? true;
  Future<void> setReminderEnabled(bool v) => _prefs.setBool('reminderEnabled', v);

  /// قبل خروج الوقت بكام دقيقة.
  int get reminderMinutes => _prefs.getInt('reminderMinutes') ?? 30;
  Future<void> setReminderMinutes(int v) => _prefs.setInt('reminderMinutes', v);
}
