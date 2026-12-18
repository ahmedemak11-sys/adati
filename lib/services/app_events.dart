import 'package:flutter/foundation.dart';

/// إشارات بين الشاشات: لما بيانات تتغير، أو لما تنبيه يطلب فتح تبويب معين.
class AppEvents {
  AppEvents._();

  /// بيزيد كل ما البيانات تتغير عشان الشاشات تعيد التحميل.
  static final dataVersion = ValueNotifier<int>(0);

  /// التبويب المطلوب (0 يومي، 1 الصلاة، 2 الأذكار، 3 القرآن، 4 تقدمي).
  static final tab = ValueNotifier<int>(0);

  /// فئة الأذكار المطلوبة لما تنبيه يفتح تبويب الأذكار.
  static final azkarCategory = ValueNotifier<String?>(null);

  static void changed() => dataVersion.value++;
}
