/// Exact money in minor units (cents). Matches the database's numeric(12,2).
final class Money implements Comparable<Money> {
  const Money(this.cents);
  const Money.zero() : cents = 0;

  factory Money.fromDecimal(num value) => Money((value * 100).round());

  /// Parses user input exactly (no floating point); accepts Arabic-Indic digits and
  /// separators. More than two decimals is rejected rather than silently rounded.
  static Money? tryParse(String input) {
    final s = _normalizeNumber(input);
    if (s == null) return null;
    final m = RegExp(r'^(-?)(\d+)(?:\.(\d{1,2}))?$').firstMatch(s);
    if (m == null) return null;
    final whole = int.tryParse(m.group(2)!);
    if (whole == null) return null;
    final frac = int.parse((m.group(3) ?? '').padRight(2, '0'));
    final cents = whole * 100 + frac;
    return Money(m.group(1) == '-' ? -cents : cents);
  }

  final int cents;

  double get decimal => cents / 100;
  bool get isZero => cents == 0;
  bool get isNegative => cents < 0;
  bool get isPositive => cents > 0;

  Money operator +(Money other) => Money(cents + other.cents);
  Money operator -(Money other) => Money(cents - other.cents);
  Money operator -() => Money(-cents);
  bool operator <(Money other) => cents < other.cents;
  bool operator >(Money other) => cents > other.cents;
  bool operator <=(Money other) => cents <= other.cents;
  bool operator >=(Money other) => cents >= other.cents;

  /// Line total, rounded half away from zero (same as PostgreSQL round()).
  Money timesQuantity(num quantity) => Money((cents * quantity).round());

  @override
  int compareTo(Money other) => cents.compareTo(other.cents);

  @override
  bool operator ==(Object other) => other is Money && other.cents == cents;

  @override
  int get hashCode => cents.hashCode;

  @override
  String toString() => 'Money($cents)';
}

/// Parses a decimal typed by the user. Returns null when invalid.
num? parseNumber(String input) {
  final s = _normalizeNumber(input);
  if (s == null) return null;
  return num.tryParse(s);
}

/// Western-digit canonical form (`-?\d+(\.\d+)?`) or null.
/// A comma used as thousands separator ("1,500", "12,345,678") is recognised only
/// when every group after the first has exactly three digits; otherwise a comma is
/// a decimal separator ("1,5" -> 1.5). Without this, "1,500" would silently become 1.5.
String? _normalizeNumber(String input) {
  var s = input.trim();
  if (s.isEmpty) return null;
  const arabicDigits = '٠١٢٣٤٥٦٧٨٩';
  const easternDigits = '۰۱۲۳۴۵۶۷۸۹';
  final buffer = StringBuffer();
  for (final rune in s.runes) {
    final ch = String.fromCharCode(rune);
    final a = arabicDigits.indexOf(ch);
    final e = easternDigits.indexOf(ch);
    if (a >= 0) {
      buffer.write(a);
    } else if (e >= 0) {
      buffer.write(e);
    } else if (ch == ' ' || ch == '\u00a0') {
      continue;
    } else if (ch == '٬') {
      buffer.write(','); // Arabic thousands separator
    } else if (ch == '،') {
      buffer.write(',');
    } else if (ch == '٫') {
      buffer.write('.');
    } else {
      buffer.write(ch);
    }
  }
  s = buffer.toString();
  if (RegExp(r'^-?\d{1,3}(,\d{3})+(\.\d+)?$').hasMatch(s)) {
    s = s.replaceAll(',', '');
  } else {
    s = s.replaceAll(',', '.');
  }
  return RegExp(r'^-?\d+(\.\d+)?$').hasMatch(s) ? s : null;
}
