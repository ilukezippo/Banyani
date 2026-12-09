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
  test('comma_as_decimal_rejected_12_50',
      () => expect(() => parseFils('12,50'), throwsFormatException));
  test('comma_as_decimal_rejected_1_5',
      () => expect(() => parseFils('1,5'), throwsFormatException));
  test('arabic_comma_as_decimal_rejected',
      () => expect(() => parseFils('٥،٢٥'), throwsFormatException));
  test('grouped_thousands_with_decimals_ok',
      () => expect(parseFils('1,000.5'), 1000500));
  test('millions_grouped_ok', () => expect(parseFils('1,250,000'), 1250000000));
  test('bad_grouping_rejected',
      () => expect(() => parseFils('1,00,000'), throwsFormatException));
  test('formatFils_ar',
      () => expect(formatFils(12500000, locale: 'ar'), '12,500.000 د.ك'));
  test('formatFils_en',
      () => expect(formatFils(12500000, locale: 'en'), 'KWD 12,500.000'));
  test('formatFils_negative',
      () => expect(formatFils(-1500, locale: 'en'), 'KWD -1.500'));
  test('formatFils_plain_no_currency',
      () => expect(formatFilsPlain(1000500), '1,000.500'));
}
