import 'package:nepali_utils/nepali_utils.dart';

/// All date math/storage stays in AD (`DateTime`) throughout the app --
/// per the spec's "standardized backend representation" rule, the backend
/// never sees a BS date. This file only converts for *display* and for the
/// BS date-picker's return value, both of which hand back a plain AD
/// [DateTime] immediately.
const List<String> bsMonthNamesEn = [
  'Baishakh', 'Jestha', 'Ashadh', 'Shrawan', 'Bhadra', 'Ashwin',
  'Kartik', 'Mangsir', 'Poush', 'Magh', 'Falgun', 'Chaitra',
];

const List<String> bsMonthNamesNe = [
  'बैशाख', 'जेठ', 'असार', 'श्रावण', 'भदौ', 'असोज',
  'कार्तिक', 'मंसिर', 'पुष', 'माघ', 'फागुन', 'चैत',
];

const List<String> _devanagariDigits = ['०', '१', '२', '३', '४', '५', '६', '७', '८', '९'];

String _toDevanagariDigits(int number) =>
    number.toString().split('').map((c) => _devanagariDigits[int.parse(c)]).join();

String formatDateForDisplay(DateTime adDate, {required bool useBsCalendar, required bool isNepali}) {
  if (!useBsCalendar) {
    return '${adDate.year}-${adDate.month.toString().padLeft(2, '0')}-${adDate.day.toString().padLeft(2, '0')}';
  }
  final bs = NepaliDateTime.fromDateTime(adDate);
  final monthName = isNepali ? bsMonthNamesNe[bs.month - 1] : bsMonthNamesEn[bs.month - 1];
  final day = isNepali ? _toDevanagariDigits(bs.day) : bs.day.toString();
  final year = isNepali ? _toDevanagariDigits(bs.year) : bs.year.toString();
  return '$day $monthName $year';
}
