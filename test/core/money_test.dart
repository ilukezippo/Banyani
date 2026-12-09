import 'package:banyani/core/money.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('parseFils_plain', () => expect(parseFils('1000'), 1000000));
  test('parseFils_decimals', () => expect(parseFils('12,500.250'), 12500250));
  test('parseFils_arabic_digits', () => expect(parseFils('١٬٠٠٠٫٥'), 1000500));
  test('parseFils_spaces_trimmed', () => expect(parseFils(' 7 '), 7000));
  test('parseFils_too_many_decimals',
      () => expect(() => parseFils('1.2345'), throwsFormatException));
  test('parseFils_negative_rejected',
      () => expect(() => parseFils('-5'), throwsFormatException));
  test('parseFils_garbage_rejected',
      () => expect(() => parseFils('12a'), throwsFormatException));
  test('parseFils_empty_rejected',
      () => expect(() => parseFils(''), throwsFormatException));
  test('parseFils_signed_allowed_when_requested',
      () => expect(parseFils('-1.5', allowNegative: true), -1500));
  test('formatFils_ar',
      () => expect(formatFils(12500000, locale: 'ar'), '12,500.000 د.ك'));
  test('formatFils_en',
      () => expect(formatFils(12500000, locale: 'en'), 'KWD 12,500.000'));
  test('formatFils_negative',
      () => expect(formatFils(-1500, locale: 'en'), 'KWD -1.500'));
  test('formatFils_plain_no_currency',
      () => expect(formatFilsPlain(1000500), '1,000.500'));
}
