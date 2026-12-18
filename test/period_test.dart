import 'package:adati/services/period_stats.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('week starts on Saturday', () {
    // الجمعة 18 ديسمبر 2026.
    final (from, to) = periodRange(Period.week, DateTime(2026, 12, 18));
    expect(from, DateTime(2026, 12, 12));
    expect(from.weekday, DateTime.saturday);
    expect(to, DateTime(2026, 12, 18));
    final (f2, _) = periodRange(Period.week, DateTime(2026, 12, 19));
    expect(f2, DateTime(2026, 12, 19));
  });

  test('month and navigation', () {
    final (from, to) = periodRange(Period.month, DateTime(2026, 2, 10));
    expect(from, DateTime(2026, 2, 1));
    expect(to, DateTime(2026, 2, 28));
    expect(previousAnchor(Period.month, DateTime(2026, 1, 31)), DateTime(2025, 12, 1));
    expect(nextAnchor(Period.week, DateTime(2026, 12, 12)), DateTime(2026, 12, 19));
  });

  test('metric ratio', () {
    expect(const Metric(3, 4).ratio, 0.75);
    expect(const Metric(0, 0).ratio, 0);
  });
}
