import 'package:dukkanati/core/launch.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('SMS recipient normalization rejects missing and malformed numbers', () {
    expect(normalizedSmsRecipient(null), isNull);
    expect(normalizedSmsRecipient('---'), isNull);
    expect(normalizedSmsRecipient('12345'), isNull);
    expect(normalizedSmsRecipient('++972 59 123 4567'), isNull);
  });

  test(
    'SMS recipient normalization keeps a valid local or international number',
    () {
      expect(normalizedSmsRecipient('059-123-4567'), '0591234567');
      expect(normalizedSmsRecipient('+972 (59) 123-4567'), '+972591234567');
    },
  );
}
