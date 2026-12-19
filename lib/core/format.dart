import 'config.dart';
import 'money.dart';

String _group(String digits) {
  final out = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) out.write(',');
    out.write(digits[i]);
  }
  return out.toString();
}

/// "1,234.50 ₪". Western digits, two decimals.
String formatMoney(Money money, {bool symbol = true}) {
  final abs = money.cents.abs();
  final whole = _group((abs ~/ 100).toString());
  final frac = (abs % 100).toString().padLeft(2, '0');
  final sign = money.isNegative ? '-' : '';
  final text = '$sign$whole.$frac';
  return symbol ? '$text ${Config.currencySymbol}' : text;
}

String formatQty(num value) {
  if (value == value.roundToDouble()) return value.toInt().toString();
  var s = value.toStringAsFixed(3);
  s = s.replaceFirst(RegExp(r'0+$'), '');
  return s.endsWith('.') ? s.substring(0, s.length - 1) : s;
}

String _two(int v) => v.toString().padLeft(2, '0');

String formatDate(DateTime d) => '${d.year}-${_two(d.month)}-${_two(d.day)}';

String formatDateTime(DateTime d) =>
    '${formatDate(d)} ${_two(d.hour)}:${_two(d.minute)}';

DateTime dayStart(DateTime d) => DateTime(d.year, d.month, d.day);

/// Local phone number -> digits for wa.me (assumes Config.defaultCountryCode).
String? whatsappNumber(String? phone) {
  if (phone == null) return null;
  var digits = phone.replaceAll(RegExp(r'[^0-9+]'), '');
  if (digits.isEmpty) return null;
  if (digits.startsWith('+')) return digits.substring(1);
  if (digits.startsWith('00')) return digits.substring(2);
  if (digits.startsWith('0')) {
    return '${Config.defaultCountryCode}${digits.substring(1)}';
  }
  return digits;
}
