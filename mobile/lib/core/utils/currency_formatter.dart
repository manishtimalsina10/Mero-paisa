/// Formats amounts using Nepali digit grouping (2-3-3 from the right), e.g.
/// 1500000 -> "15,00,000", not the Western "1,500,000". Takes the raw
/// decimal string the backend returns (e.g. "1000.00") rather than a double,
/// so display never goes through a float round-trip of a monetary value.
String formatCurrency(String rawAmount, {bool showSymbol = true}) {
  final isNegative = rawAmount.startsWith('-');
  final unsigned = isNegative ? rawAmount.substring(1) : rawAmount;
  final parts = unsigned.split('.');
  final integerPart = parts[0];
  final decimalPart = (parts.length > 1 ? parts[1] : '00').padRight(2, '0').substring(0, 2);

  final grouped = _groupNepali(integerPart);
  final sign = isNegative ? '-' : '';
  final symbol = showSymbol ? 'रु. ' : '';
  return '$sign$symbol$grouped.$decimalPart';
}

String _groupNepali(String digits) {
  if (digits.length <= 3) return digits;

  final lastThree = digits.substring(digits.length - 3);
  var remaining = digits.substring(0, digits.length - 3);

  final groups = <String>[];
  while (remaining.length > 2) {
    groups.insert(0, remaining.substring(remaining.length - 2));
    remaining = remaining.substring(0, remaining.length - 2);
  }
  if (remaining.isNotEmpty) groups.insert(0, remaining);

  return '${groups.join(',')},$lastThree';
}
