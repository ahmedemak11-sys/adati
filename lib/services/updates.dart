import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:ota_update/ota_update.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// نسخة جديدة منشورة في مستودع التحديثات.
class AppUpdate {
  const AppUpdate({
    required this.versionName,
    required this.buildNumber,
    required this.apkUrl,
    required this.notes,
  });
  final String versionName;
  final int buildNumber;
  final String apkUrl;
  final String notes;
}

/// فحص التحديثات من المستودع العام adati-releases. لو مفيش نت، بيرجع null
/// بهدوء والتطبيق يفضل شغال عادي.
///
/// المستودع فيه ملف latest.json على الشكل ده:
/// {"version": "1.1.0", "build": 2, "apk": "apks/adati-1.1.0.apk", "notes": "..."}
class UpdateService {
  UpdateService._();

  static const _base =
      'https://raw.githubusercontent.com/ahmedemak11-sys/adati-releases/main/';
  /// التطبيق بيفحص كل ما يتفتح أو يرجعله، والمدة دي بس عشان مايكررش الفحص
  /// لو اتقفل واتفتح بسرعة.
  static const _checkEvery = Duration(minutes: 2);

  /// يحوّل محتوى latest.json لتحديث، أو null لو الملف مش سليم.
  static AppUpdate? parseManifest(String body) {
    try {
      final j = jsonDecode(body) as Map<String, dynamic>;
      final apk = j['apk'] as String;
      return AppUpdate(
        versionName: j['version'] as String,
        buildNumber: (j['build'] as num).toInt(),
        apkUrl: apk.startsWith('http') ? apk : '$_base$apk',
        notes: (j['notes'] as String? ?? '').trim(),
      );
    } catch (_) {
      return null;
    }
  }

  /// [force] بيتجاهل المدة بين كل فحص والتاني (للفحص اليدوي من الإعدادات).
  static Future<AppUpdate?> check({bool force = false}) async {
    final prefs = await SharedPreferences.getInstance();
    final last = prefs.getInt('lastUpdateCheck') ?? 0;
    final now = DateTime.now().millisecondsSinceEpoch;
    if (!force && now - last < _checkEvery.inMilliseconds) {
      return _cached(prefs);
    }
    try {
      final res = await http
          .get(Uri.parse('${_base}latest.json?t=$now'))
          .timeout(const Duration(seconds: 15));
      if (res.statusCode != 200) return await _cached(prefs);
      final update = parseManifest(res.body);
      await prefs.setInt('lastUpdateCheck', now);
      if (update == null) {
        await prefs.remove('pendingUpdate');
        return null;
      }
      await prefs.setString(
          'pendingUpdate',
          jsonEncode({
            'v': update.versionName,
            'b': update.buildNumber,
            'u': update.apkUrl,
            'n': update.notes,
          }));
      return await _isNewer(update) ? update : null;
    } catch (_) {
      return await _cached(prefs); // مفيش نت: نعرض آخر تحديث عرفناه لو فيه.
    }
  }

  static Future<AppUpdate?> _cached(SharedPreferences prefs) async {
    final raw = prefs.getString('pendingUpdate');
    if (raw == null) return null;
    final j = jsonDecode(raw) as Map<String, dynamic>;
    final u = AppUpdate(
      versionName: j['v'] as String,
      buildNumber: j['b'] as int,
      apkUrl: j['u'] as String,
      notes: j['n'] as String,
    );
    return await _isNewer(u) ? u : null;
  }

  static Future<bool> _isNewer(AppUpdate u) async {
    final info = await PackageInfo.fromPlatform();
    return u.buildNumber > (int.tryParse(info.buildNumber) ?? 0);
  }

  static Future<String> currentVersion() async {
    final info = await PackageInfo.fromPlatform();
    return info.version;
  }

  /// تنزيل التحديث وفتح شاشة التثبيت. البيانات بتفضل زي ما هي.
  static Stream<OtaEvent> install(AppUpdate u) => OtaUpdate().execute(
        u.apkUrl,
        destinationFilename: 'adati-${u.versionName}.apk',
      );
}
