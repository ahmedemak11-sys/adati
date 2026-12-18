import '../data/database.dart';
import '../data/settings.dart';
import '../models/prayer.dart';

const quranPages = 604;

/// الجزء اللي فيه صفحة معينة (مصحف المدينة).
int juzOfPage(int page) {
  if (page < 22) return 1;
  final j = (page - 2) ~/ 20 + 1;
  return j > 30 ? 30 : j;
}

class QuranService {
  QuranService(this.settings);
  final AppSettings settings;
  final _db = AppDatabase.instance;

  /// سجّل إنك وصلت لصفحة [page]. لو رقمها أقل من مكانك الحالي يبقى بدأت ختمة جديدة.
  Future<int> readUntil(DateTime date, int page) async {
    page = page.clamp(1, quranPages);
    final pos = settings.quranPosition;
    int delta;
    if (page > pos) {
      delta = page - pos;
    } else if (page < pos) {
      delta = quranPages - pos + page;
      await settings.setKhatmas(settings.khatmas + 1);
    } else {
      return 0;
    }
    await _add(date, delta, page);
    return delta;
  }

  /// قريت [pages] صفحة من مكانك الحالي.
  Future<void> readPages(DateTime date, int pages) async {
    if (pages <= 0) return;
    var page = settings.quranPosition + pages;
    if (page >= quranPages) {
      if (page > quranPages) page -= quranPages;
      await settings.setKhatmas(settings.khatmas + 1);
    }
    await _add(date, pages, page);
  }

  Future<void> _add(DateTime date, int delta, int newPos) async {
    final day = dayKey(date);
    final existing = await _db.quranFor(day);
    await _db.setQuran(day, (existing?.pages ?? 0) + delta, newPos);
    await settings.setQuranPosition(newPos == quranPages ? 0 : newPos);
  }

  /// عدّل مكانك في المصحف من غير ما يتحسب قراءة (لو بتبدأ أو بتصحح).
  Future<void> setPosition(int page) =>
      settings.setQuranPosition(page.clamp(0, quranPages - 1));

  /// ورد يوم: من صفحة كام لصفحة كام، على حسب مكانك أول اليوم والهدف اليومي.
  /// [readToday] الصفحات اللي اتقرت النهارده (عشان نعرف كنت فين الصبح).
  (int, int) wirdRange(int readToday) {
    var start = settings.quranPosition - readToday + 1;
    if (start < 1) start += quranPages;
    var end = start + settings.quranDailyPages - 1;
    if (end > quranPages) end -= quranPages;
    return (start, end);
  }

  /// امسح قراءة النهارده ورجّع مكانك زي ما كان الصبح.
  Future<void> undoDay(DateTime date) async {
    final day = dayKey(date);
    final e = await _db.quranFor(day);
    if (e == null) return;
    var before = settings.quranPosition - e.pages;
    if (before < 0) {
      before += quranPages;
      if (settings.khatmas > 0) await settings.setKhatmas(settings.khatmas - 1);
    }
    await settings.setQuranPosition(before);
    await _db.setQuran(day, 0, 0);
  }
}
