// Money is always an `int` number of fils (1 KWD = 1000 fils).

const _arabicDigits = '٠١٢٣٤٥٦٧٨٩';
const _persianDigits = '۰۱۲۳۴۵۶۷۸۹';

String _normalize(String input) {
  final b = StringBuffer();
  for (final ch in input.trim().split('')) {
    final a = _arabicDigits.indexOf(ch);
    final p = _persianDigits.indexOf(ch);
    if (a >= 0) {
      b.write(a);
    } else if (p >= 0) {
      b.write(p);
    } else if (ch == '٫') {
      b.write('.');
    } else if (ch == '٬' || ch == '،') {
      b.write(',');
    } else if (ch == ' ') {
      // spaces dropped
    } else {
      b.write(ch);
    }
  }
  return b.toString();
}

// Thousands separators are only accepted in proper groups of three, so a
// comma typed as a decimal point ("12,50") is rejected, never misread.
final _pattern = RegExp(r'^(-)?(\d{1,3}(?:,\d{3})+|\d+)(?:\.(\d{1,3}))?$');

/// Parses a user-typed amount into fils. Throws [FormatException] for
/// anything that is not an exact amount with at most 3 decimals.
int parseFils(String input, {bool allowNegative = false}) {
  final s = _normalize(input);
  final m = _pattern.firstMatch(s);
  if (m == null) throw FormatException('Invalid amount', input);
  final negative = m.group(1) != null;
  if (negative && !allowNegative) {
    throw FormatException('Negative amount', input);
  }
  final whole = int.parse(m.group(2)!.replaceAll(',', ''));
  final frac = int.parse((m.group(3) ?? '').padRight(3, '0'));
  final v = whole * 1000 + frac;
  return negative ? -v : v;
}

/// `12,500.000` without currency.
String formatFilsPlain(int fils) {
  final neg = fils < 0;
  final abs = fils.abs();
  final whole = (abs ~/ 1000).toString();
  final frac = (abs % 1000).toString().padLeft(3, '0');
  final grouped = StringBuffer();
  for (var i = 0; i < whole.length; i++) {
    if (i > 0 && (whole.length - i) % 3 == 0) grouped.write(',');
    grouped.write(whole[i]);
  }
  return '${neg ? '-' : ''}$grouped.$frac';
}

String formatFils(int fils, {required String locale}) {
  final plain = formatFilsPlain(fils);
  return locale.startsWith('ar') ? '$plain د.ك' : 'KWD $plain';
}

/// An installment typed either as an amount ("1,990") or as a percentage of
/// the contract total ("40%" / "٤٠٪"). Percent results round to the nearest fils.
int parseInstallment(String input, int totalFils) {
  final s = input.trim();
  if (s.endsWith('%') || s.endsWith('٪')) {
    // parseFils gives the percent ×1000 (e.g. 12.5% → 12500).
    final pctMilli = parseFils(s.substring(0, s.length - 1));
    if (pctMilli > 100000) throw FormatException('Percent over 100', input);
    return (totalFils * pctMilli + 50000) ~/ 100000;
  }
  return parseFils(s);
}
