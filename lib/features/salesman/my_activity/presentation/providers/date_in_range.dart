import 'package:flutter/material.dart' show DateTimeRange, DateUtils;

/// [date] chuni hui tareekhon ke andar hai? (dono din shamil; null = sab)
bool dateInRange(DateTime date, DateTimeRange? range) {
  if (range == null) return true;
  final day = DateUtils.dateOnly(date.toLocal());
  return !day.isBefore(range.start) && !day.isAfter(range.end);
}
