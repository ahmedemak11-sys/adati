/// ذكر واحد في قايمة (صباح / مساء / ورد شخصي).
class Zikr {
  Zikr({
    required this.id,
    required this.category,
    required this.text,
    required this.count,
    this.virtue = '',
    this.source = '',
    this.sort = 0,
  });
  final int id;
  final String category; // morning | evening | personal
  String text;
  int count;
  String virtue;
  String source;
  int sort;

  factory Zikr.fromRow(Map<String, Object?> r) => Zikr(
        id: r['id'] as int,
        category: r['category'] as String,
        text: r['text'] as String,
        count: r['count'] as int,
        virtue: (r['virtue'] as String?) ?? '',
        source: (r['source'] as String?) ?? '',
        sort: (r['sort'] as int?) ?? 0,
      );
}

enum AzkarCategory { morning, evening, personal }

extension AzkarCategoryInfo on AzkarCategory {
  String get arabicName => switch (this) {
        AzkarCategory.morning => 'أذكار الصباح',
        AzkarCategory.evening => 'أذكار المساء',
        AzkarCategory.personal => 'وردي اليومي',
      };
}

enum HabitKind { check, count }

/// عادة مخصصة زي الصدقة اليومية أو صيام الاثنين والخميس.
class Habit {
  Habit({
    this.id,
    required this.name,
    this.icon = 'star',
    this.kind = HabitKind.check,
    this.target = 1,
    this.unit = '',
    this.weekdays = const {1, 2, 3, 4, 5, 6, 7},
    this.reminder,
    this.sort = 0,
  });
  int? id;
  String name;
  String icon;
  HabitKind kind;
  int target;
  String unit;

  /// أيام الأسبوع بترقيم DateTime.weekday (الاثنين = 1 ... الأحد = 7).
  Set<int> weekdays;

  /// وقت التذكير "HH:mm" أو null.
  String? reminder;
  int sort;

  bool isDueOn(DateTime day) => weekdays.contains(day.weekday);

  Map<String, Object?> toRow() => {
        if (id != null) 'id': id,
        'name': name,
        'icon': icon,
        'kind': kind.name,
        'target': target,
        'unit': unit,
        'weekdays': (weekdays.toList()..sort()).join(','),
        'reminder': reminder,
        'sort': sort,
      };

  factory Habit.fromRow(Map<String, Object?> r) => Habit(
        id: r['id'] as int,
        name: r['name'] as String,
        icon: (r['icon'] as String?) ?? 'star',
        kind: HabitKind.values.byName(r['kind'] as String),
        target: r['target'] as int,
        unit: (r['unit'] as String?) ?? '',
        weekdays: ((r['weekdays'] as String?) ?? '')
            .split(',')
            .where((s) => s.isNotEmpty)
            .map(int.parse)
            .toSet(),
        reminder: r['reminder'] as String?,
        sort: (r['sort'] as int?) ?? 0,
      );
}

/// قراءة قرآن في يوم: عدد الصفحات وآخر صفحة وصلتلها.
class QuranEntry {
  const QuranEntry(this.day, this.pages, this.lastPage);
  final String day;
  final int pages;
  final int lastPage;
}
