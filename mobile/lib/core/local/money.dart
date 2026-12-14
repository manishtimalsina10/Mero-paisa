import '../network/api_exception.dart';

/// Money helpers for offline guest mode. Amounts are kept as whole paisa
/// (integers) so local balance arithmetic never picks up floating-point
/// rounding errors, and are exchanged with the rest of the app as the same
/// decimal strings the backend uses ("1250.50").

/// Parses a user-entered or stored amount such as "300", "300.5" or
/// "1250.75" into paisa. Rejects anything with more than 2 decimal places,
/// mirroring what the backend can actually store.
int parsePaisa(String raw, {String field = 'Amount'}) {
  final value = raw.trim().replaceAll(',', '');
  final match = RegExp(r'^(-)?(\d+)(?:\.(\d{1,2}))?$').firstMatch(value);
  if (match == null) {
    if (RegExp(r'^-?\d+\.\d{3,}$').hasMatch(value)) {
      throw ApiException('$field can have at most 2 decimal places.', statusCode: 422);
    }
    throw ApiException('$field must be a valid number.', statusCode: 422);
  }
  final negative = match.group(1) != null;
  final rupees = int.parse(match.group(2)!);
  final paisa = int.parse((match.group(3) ?? '0').padRight(2, '0'));
  final total = rupees * 100 + paisa;
  return negative ? -total : total;
}

/// Formats paisa back into the backend's decimal-string shape, e.g. 125050 -> "1250.50".
String formatPaisa(int paisa) {
  final negative = paisa < 0;
  final abs = paisa.abs();
  final rupees = abs ~/ 100;
  final cents = (abs % 100).toString().padLeft(2, '0');
  return '${negative ? '-' : ''}$rupees.$cents';
}
