/// Calendar-month arithmetic for recurrence (e.g. 12.08.2026 + 12 → 12.08.2027).
///
/// Clamps the day when the target month is shorter (31 Jan + 1 month → 28/29 Feb).
DateTime addCalendarMonths(DateTime date, int months) {
  final year = date.year + ((date.month - 1 + months) ~/ 12);
  final month = (date.month - 1 + months) % 12 + 1;
  final day = date.day;
  final lastDay = DateTime(year, month + 1, 0).day;
  return DateTime(year, month, day > lastDay ? lastDay : day);
}

/// Date-only (local) compare helper.
DateTime dateOnly(DateTime value) =>
    DateTime(value.year, value.month, value.day);
