/// الصلوات الخمس وحالات تسجيلها.
enum Prayer { fajr, dhuhr, asr, maghrib, isha }

extension PrayerInfo on Prayer {
  String get arabicName => switch (this) {
        Prayer.fajr => 'الفجر',
        Prayer.dhuhr => 'الظهر',
        Prayer.asr => 'العصر',
        Prayer.maghrib => 'المغرب',
        Prayer.isha => 'العشاء',
      };
}

enum PrayerStatus { onTime, late, qada, missed }

extension PrayerStatusInfo on PrayerStatus {
  String get arabicName => switch (this) {
        PrayerStatus.onTime => 'في وقتها',
        PrayerStatus.late => 'متأخرة',
        PrayerStatus.qada => 'قضاء',
        PrayerStatus.missed => 'فاتتني',
      };

  /// هل الصلاة اتصلت (بأي شكل)؟
  bool get isPrayed => this != PrayerStatus.missed;
}

/// مفتاح اليوم بصيغة yyyy-MM-dd حسب التوقيت المحلي.
String dayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
