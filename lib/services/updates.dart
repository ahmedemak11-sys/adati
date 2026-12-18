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

/// فحص التحديثات من GitHub Releases. لو مفيش نت، بيرجع null بهدوء
/// والتطبيق يفضل شغال عادي.
///
/// كل نسخة بتتنشر بـ tag على شكل v1.1.0+2 (الرقم بعد + هو رقم البناء)
/// ومعاها ملف .apk.
class UpdateService {
  UpdateService._();

  static const _latestUrl =
      'https://api.github.com/repos/ahmedemak11-sys/adati-releases/releases/latest';
  static const _checkEvery = Duration(hours: 6);

  /// رقم البناء من الـ tag، مثلًا v1.1.0+2 ترجع 2.
  static int? buildFromTag(String tag) {
    final plus = tag.lastIndexOf('+');
    if (plus < 0) return null;
    return int.tryParse(tag.substring(plus + 1));
  }

  static String versionFromTag(String tag) {
    var v = tag.startsWith('v') ? tag.substring(1) : tag;
    final plus = v.indexOf('+');
    if (plus >= 0) v = v.substring(0, plus);
    return v;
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
          .get(Uri.parse(_latestUrl),
              headers: {'Accept': 'application/vnd.github+json'})
          .timeout(const Duration(seconds: 15));
      if (res.statusCode != 200) return null;
      final json = jsonDecode(res.body) as Map<String, dynamic>;
      final tag = json['tag_name'] as String? ?? '';
      final build = buildFromTag(tag);
      final assets = (json['assets'] as List? ?? []).cast<Map<String, dynamic>>();
      final apk = assets.where((a) => (a['name'] as String).endsWith('.apk'));
      await prefs.setInt('lastUpdateCheck', now);
      if (build == null || apk.isEmpty) {
        await prefs.remove('pendingUpdate');
        return null;
      }
      final update = AppUpdate(
        versionName: versionFromTag(tag),
        buildNumber: build,
        apkUrl: apk.first['browser_download_url'] as String,
        notes: (json['body'] as String? ?? '').trim(),
      );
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
      return null; // مفيش نت أو GitHub مش متاح: نكمل عادي.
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
