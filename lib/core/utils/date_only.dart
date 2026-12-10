/// A calendar date without time, formatted YYYY-MM-DD. Lexicographic order equals chronological order.
library;

typedef DateOnly = String;

final _pattern = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$');

bool isValidDateOnly(String value) {
  final match = _pattern.firstMatch(value);
  if (match == null) return false;
  final y = int.parse(match.group(1)!);
  final m = int.parse(match.group(2)!);
  final d = int.parse(match.group(3)!);
  final date = DateTime.utc(y, m, d);
  return date.year == y && date.month == m && date.day == d;
}

DateTime toUtcDate(DateOnly value) {
  final parts = value.split('-').map(int.parse).toList();
  return DateTime.utc(parts[0], parts[1], parts[2]);
}

/// Formats the calendar day of [date] (its own year/month/day fields, local or UTC).
DateOnly dateOnlyOf(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

/// The device's local date.
DateOnly todayLocal([DateTime? now]) => dateOnlyOf((now ?? DateTime.now()).toLocal());

DateOnly addDays(DateOnly value, int days) {
  final date = toUtcDate(value);
  return dateOnlyOf(DateTime.utc(date.year, date.month, date.day + days));
}

/// Adds months keeping the day; if the target month is shorter, uses its last day (Jan 31 + 1 = Feb 28).
DateOnly addMonths(DateOnly value, int months) {
  final date = toUtcDate(value);
  final monthIndex = date.month - 1 + months;
  final year = date.year + (monthIndex / 12).floor();
  final month = monthIndex % 12; // Dart % is always non-negative for a positive divisor.
  final lastDay = DateTime.utc(year, month + 2, 0).day;
  return dateOnlyOf(DateTime.utc(year, month + 1, date.day < lastDay ? date.day : lastDay));
}

int daysBetween(DateOnly from, DateOnly to) =>
    (toUtcDate(to).difference(toUtcDate(from)).inHours / 24).round();

String monthOf(DateOnly value) => value.substring(0, 7);

DateOnly startOfMonth(DateOnly value) => '${value.substring(0, 7)}-01';

DateOnly endOfMonth(DateOnly value) => addDays(addMonths(startOfMonth(value), 1), -1);

/// Sunday of the week (Monday to Sunday) that contains [value].
DateOnly endOfWeek(DateOnly value) => addDays(value, DateTime.sunday - toUtcDate(value).weekday);
