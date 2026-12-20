import 'package:dukkanati/core/errors.dart';
import 'package:dukkanati/core/format.dart';
import 'package:dukkanati/core/money.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Money', () {
    test('exact cents arithmetic', () {
      expect((Money.fromDecimal(0.1) + Money.fromDecimal(0.2)).cents, 30);
      expect(Money.fromDecimal(10.5).timesQuantity(3).cents, 3150);
      expect(
        Money.fromDecimal(19.99).timesQuantity(2.5).cents,
        4998,
      ); // 4997.5 rounds half away
    });

    test('parses Arabic digits and separators', () {
      expect(Money.tryParse('١٢٣٫٥٠')?.cents, 12350);
      expect(Money.tryParse('1,5')?.cents, 150);
      expect(Money.tryParse('  42 ')?.cents, 4200);
    });

    test('thousands separators are not mistaken for decimals', () {
      expect(Money.tryParse('1,500')?.cents, 150000);
      expect(Money.tryParse('12,345.50')?.cents, 1234550);
      expect(Money.tryParse('1,5')?.cents, 150);
      expect(Money.tryParse('1,50')?.cents, 150);
      expect(Money.tryParse('١٬٥٠٠')?.cents, 150000);
    });

    test('exact parsing: no float drift, more than 2 decimals rejected', () {
      expect(Money.tryParse('0.29')?.cents, 29);
      expect(Money.tryParse('1.005'), isNull);
      expect(Money.tryParse('-5')?.cents, -500);
    });

    test('rejects invalid input', () {
      expect(Money.tryParse(''), isNull);
      expect(Money.tryParse('abc'), isNull);
      expect(Money.tryParse('1.2.3'), isNull);
    });
  });

  group('format', () {
    test('formatMoney groups thousands and keeps sign', () {
      expect(formatMoney(const Money(123450), symbol: false), '1,234.50');
      expect(formatMoney(const Money(-5), symbol: false), '-0.05');
      expect(
        formatMoney(const Money(100000000), symbol: false),
        '1,000,000.00',
      );
    });

    test('formatQty trims zeros', () {
      expect(formatQty(3), '3');
      expect(formatQty(2.5), '2.5');
      expect(formatQty(0.125), '0.125');
    });

    test('formatDate is zero padded', () {
      expect(formatDate(DateTime(2026, 3, 5)), '2026-03-05');
    });

    test('whatsappNumber normalizes local and international numbers', () {
      expect(whatsappNumber('0599 123 456'), '970599123456');
      expect(whatsappNumber('+970599123456'), '970599123456');
      expect(whatsappNumber('00972501234567'), '972501234567');
      expect(whatsappNumber(null), isNull);
      expect(whatsappNumber('   '), isNull);
    });
  });

  group('errors', () {
    test('describeError maps stock errors to Arabic with product name', () {
      final m = describeError(
        Exception(
          'PostgrestException(message: Insufficient stock for Milk, code: P0001)',
        ),
      );
      expect(m, contains('Milk'));
      expect(m, contains('المخزون'));
    });

    test('network vs auth classification', () {
      expect(
        isNetworkError(Exception('SocketException: Failed host lookup')),
        isTrue,
      );
      expect(isNetworkError(Exception('Insufficient stock for X')), isFalse);
      expect(isAuthError(Exception('JWT expired')), isTrue);
    });
  });
}
