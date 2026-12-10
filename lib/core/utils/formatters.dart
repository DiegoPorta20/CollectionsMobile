import 'package:intl/intl.dart';

import '../config/app_config.dart';
import 'date_only.dart';
import 'money.dart';

/// Display formats from docs/DISENO.md ("Formato").

/// `S/ 1,100.00`
String formatMoney(Cents cents, {String symbol = AppConfig.currencySymbol}) {
  final negative = cents < 0;
  final abs = cents.abs();
  final whole = (abs ~/ 100).toString();
  final grouped = StringBuffer();
  for (var i = 0; i < whole.length; i++) {
    if (i > 0 && (whole.length - i) % 3 == 0) grouped.write(',');
    grouped.write(whole[i]);
  }
  final fraction = (abs % 100).toString().padLeft(2, '0');
  return '${negative ? '-' : ''}$symbol $grouped.$fraction';
}

String _strip(String value) => value.replaceAll('.', '');

/// `lun 20 ene` (lists).
String formatDateShort(DateOnly date) {
  final d = toUtcDate(date);
  return '${_strip(DateFormat('EEE', 'es').format(d))} ${d.day} ${_strip(DateFormat('MMM', 'es').format(d))}';
}

/// `20/01/2025` (forms and detail).
String formatDate(DateOnly date) => DateFormat('dd/MM/yyyy', 'es').format(toUtcDate(date));

/// `lun 20/01/2025` (loan dates).
String formatDateWithWeekday(DateOnly date) {
  final d = toUtcDate(date);
  return '${_strip(DateFormat('EEE', 'es').format(d))} ${DateFormat('dd/MM/yyyy', 'es').format(d)}';
}

/// `ene` for chart axes, from `YYYY-MM`.
String formatMonthShort(String month) => _strip(DateFormat('MMM', 'es').format(toUtcDate('$month-01')));

/// `enero 2025`
String formatMonthLong(String month) => DateFormat('MMMM yyyy', 'es').format(toUtcDate('$month-01'));

String _capitalize(String text) => text.isEmpty ? text : text[0].toUpperCase() + text.substring(1);

/// `Enero 2025` (titles), from `YYYY-MM`.
String formatMonthTitle(String month) => _capitalize(formatMonthLong(month));

/// `enero`, from `YYYY-MM`.
String formatMonthName(String month) => DateFormat('MMMM', 'es').format(toUtcDate('$month-01'));

/// `Enero`, from `YYYY-MM`.
String formatMonthNameTitle(String month) => _capitalize(formatMonthName(month));

/// `hace 5 días`, `hoy`, `mañana`, `en 3 días`.
String formatRelativeDays(DateOnly date, DateOnly today) {
  final days = daysBetween(today, date);
  if (days == 0) return 'hoy';
  if (days == -1) return 'ayer';
  if (days == 1) return 'mañana';
  return days < 0 ? 'hace ${-days} días' : 'en $days días';
}

String formatTime(DateTime value) => DateFormat('HH:mm', 'es').format(value.toLocal());

/// `Miércoles, 22 de enero` (page headers).
String formatDateLong(DateOnly date) {
  final text = DateFormat("EEEE, d 'de' MMMM", 'es').format(toUtcDate(date));
  return text.isEmpty ? text : text[0].toUpperCase() + text.substring(1);
}

/// Greeting by local hour: 05–11 "Buenos días", 12–19 "Buenas tardes", otherwise "Buenas noches".
String greetingFor(DateTime localTime) {
  final h = localTime.hour;
  if (h >= 5 && h < 12) return 'Buenos días';
  if (h >= 12 && h < 20) return 'Buenas tardes';
  return 'Buenas noches';
}

/// `10 %`, `7.5 %`
String formatPercent(double value) {
  final text = value.toStringAsFixed(2).replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
  return '$text %';
}
