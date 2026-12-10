/// Money is handled as integer cents everywhere inside the domain. Spec: docs/CALCULOS.md.
library;

typedef Cents = int;

/// Integer division rounded half up, exact for big values.
BigInt divideRoundHalfUp(BigInt numerator, BigInt denominator) {
  final quotient = numerator ~/ denominator;
  final remainder = numerator.remainder(denominator);
  return remainder * BigInt.two >= denominator ? quotient + BigInt.one : quotient;
}

/// round(value × part / whole), half up, without floating point error.
Cents proportion(Cents value, Cents part, Cents whole) {
  if (whole == 0) return 0;
  return divideRoundHalfUp(BigInt.from(value) * BigInt.from(part), BigInt.from(whole)).toInt();
}

/// Converts a currency amount with at most 2 decimals (e.g. 275.5, as sent by the API) to cents.
Cents toCents(num amount) => double.parse((amount * 100).toStringAsFixed(4)).round();

/// Cents to the API representation (number with up to 2 decimals).
num fromCents(Cents cents) => cents % 100 == 0 ? cents ~/ 100 : cents / 100;

/// Parses what the user typed in a money field ("1,100.50", "1100,5", "275") into cents.
/// Returns null when it is not a valid non-negative amount with at most 2 decimals.
Cents? parseMoneyInput(String input) {
  var text = input.trim().replaceAll(' ', '');
  if (text.isEmpty) return null;
  if (text.contains('.') && text.contains(',')) {
    text = text.replaceAll(',', '');
  } else if (text.contains(',')) {
    final parts = text.split(',');
    final isDecimalComma = parts.length == 2 && parts[1].length <= 2;
    text = isDecimalComma ? text.replaceAll(',', '.') : text.replaceAll(',', '');
  }
  final match = RegExp(r'^(\d+)(?:\.(\d{0,2}))?$').firstMatch(text);
  if (match == null) return null;
  final whole = int.tryParse(match.group(1)!);
  if (whole == null) return null;
  final fraction = (match.group(2) ?? '').padRight(2, '0');
  return whole * 100 + int.parse(fraction);
}

/// Plain decimal text for prefilling inputs: 27500 -> "275.00".
String centsToInput(Cents cents) {
  final abs = cents.abs();
  return '${cents < 0 ? '-' : ''}${abs ~/ 100}.${(abs % 100).toString().padLeft(2, '0')}';
}
