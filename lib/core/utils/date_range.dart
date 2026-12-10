import 'date_only.dart';

/// Inclusive range of calendar dates (both ends count).
class DateRange {
  const DateRange(this.from, this.to);
  final DateOnly from;
  final DateOnly to;

  bool contains(DateOnly date) => date.compareTo(from) >= 0 && date.compareTo(to) <= 0;
}
