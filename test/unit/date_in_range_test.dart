import 'package:flutter/material.dart' show DateTimeRange;
import 'package:flutter_test/flutter_test.dart';
import 'package:safishoe_app/features/salesman/my_activity/presentation/providers/date_in_range.dart';

void main() {
  test('range includes the whole first and last day', () {
    final r = DateTimeRange(start: DateTime(2026, 12, 1), end: DateTime(2026, 12, 7));
    expect(dateInRange(DateTime(2026, 12, 1), r), isTrue);
    expect(dateInRange(DateTime(2026, 12, 7, 23, 59), r), isTrue);
    expect(dateInRange(DateTime(2026, 11, 30, 23, 59), r), isFalse);
    expect(dateInRange(DateTime(2026, 12, 8), r), isFalse);
    expect(dateInRange(DateTime(2020), null), isTrue);
  });
}
