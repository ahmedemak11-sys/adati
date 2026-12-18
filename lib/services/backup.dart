import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../data/database.dart';
import '../data/settings.dart';
import '../models/prayer.dart';
import 'app_events.dart';
import 'notifications.dart';

/// نسخة احتياطية لكل البيانات في ملف JSON واحد.
class BackupService {
  BackupService(this.settings);
  final AppSettings settings;

  static const _skipPrefs = {'lastUpdateCheck', 'pendingUpdate'};

  Future<void> export() async {
    final prefs = settings.prefs;
    final data = {
      'app': 'adati',
      'version': 1,
      'created': DateTime.now().toIso8601String(),
      'tables': await AppDatabase.instance.dumpAll(),
      'prefs': {
        for (final k in prefs.getKeys())
          if (!_skipPrefs.contains(k)) k: prefs.get(k),
      },
    };
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/adati-backup-${dayKey(DateTime.now())}.json');
    await file.writeAsString(jsonEncode(data));
    await SharePlus.instance.share(ShareParams(
      files: [XFile(file.path, mimeType: 'application/json')],
      subject: 'نسخة احتياطية من عادتي',
    ));
  }

  /// بيرجع true لو الاستيراد نجح.
  Future<bool> import() async {
    final picked = await FilePicker.pickFile(type: FileType.any);
    if (picked == null) return false;
    final raw = utf8.decode(await picked.readAsBytes());
    final data = jsonDecode(raw);
    if (data is! Map || data['app'] != 'adati' || data['tables'] is! Map) {
      throw const FormatException('الملف ده مش نسخة احتياطية من عادتي');
    }
    await AppDatabase.instance.restoreAll(Map<String, dynamic>.from(data['tables'] as Map));
    final prefs = settings.prefs;
    final p = data['prefs'];
    if (p is Map) {
      for (final e in p.entries) {
        final k = e.key as String, v = e.value;
        if (v is bool) {
          await prefs.setBool(k, v);
        } else if (v is int) {
          await prefs.setInt(k, v);
        } else if (v is double) {
          await prefs.setDouble(k, v);
        } else if (v is String) {
          await prefs.setString(k, v);
        }
      }
    }
    AppEvents.changed();
    await NotificationService.rescheduleAll(settings);
    return true;
  }
}
