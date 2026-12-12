import 'package:flutter/material.dart';
import 'package:nepali_utils/nepali_utils.dart';

import '../../l10n/app_localizations.dart';
import 'bs_date_utils.dart';

/// A minimal BS (Bikram Sambat) date picker: three dropdowns (year, month,
/// day) rather than a full calendar grid, since nepali_utils ships date
/// conversion/arithmetic but no picker widget of its own. Returns a plain AD
/// [DateTime] (via [NepaliDateTime.toDateTime]) so every call site keeps
/// working with AD regardless of which picker was shown.
Future<DateTime?> showBsDatePicker(
  BuildContext context, {
  required DateTime initialDate,
  required DateTime firstDate,
  required DateTime lastDate,
}) {
  final isNepali = Localizations.localeOf(context).languageCode == 'ne';
  final initialBs = NepaliDateTime.fromDateTime(initialDate);
  final firstBsYear = NepaliDateTime.fromDateTime(firstDate).year;
  final lastBsYear = NepaliDateTime.fromDateTime(lastDate).year;

  return showDialog<DateTime>(
    context: context,
    builder: (context) => _BsDatePickerDialog(
      initialYear: initialBs.year,
      initialMonth: initialBs.month,
      initialDay: initialBs.day,
      firstYear: firstBsYear,
      lastYear: lastBsYear,
      isNepali: isNepali,
    ),
  );
}

class _BsDatePickerDialog extends StatefulWidget {
  final int initialYear;
  final int initialMonth;
  final int initialDay;
  final int firstYear;
  final int lastYear;
  final bool isNepali;

  const _BsDatePickerDialog({
    required this.initialYear,
    required this.initialMonth,
    required this.initialDay,
    required this.firstYear,
    required this.lastYear,
    required this.isNepali,
  });

  @override
  State<_BsDatePickerDialog> createState() => _BsDatePickerDialogState();
}

class _BsDatePickerDialogState extends State<_BsDatePickerDialog> {
  late int _year = widget.initialYear;
  late int _month = widget.initialMonth;
  late int _day = widget.initialDay;

  int get _daysInSelectedMonth => NepaliDateTime(_year, _month, 1).totalDays;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final monthNames = widget.isNepali ? bsMonthNamesNe : bsMonthNamesEn;
    final maxDay = _daysInSelectedMonth;
    if (_day > maxDay) _day = maxDay;

    return AlertDialog(
      title: Text(l10n.selectDate),
      content: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Expanded(
            child: DropdownButton<int>(
              value: _year,
              isExpanded: true,
              items: [
                for (var y = widget.firstYear; y <= widget.lastYear; y++)
                  DropdownMenuItem(value: y, child: Text('$y')),
              ],
              onChanged: (value) => setState(() => _year = value!),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 2,
            child: DropdownButton<int>(
              value: _month,
              isExpanded: true,
              items: [
                for (var m = 1; m <= 12; m++) DropdownMenuItem(value: m, child: Text(monthNames[m - 1])),
              ],
              onChanged: (value) => setState(() => _month = value!),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: DropdownButton<int>(
              value: _day,
              isExpanded: true,
              items: [for (var d = 1; d <= maxDay; d++) DropdownMenuItem(value: d, child: Text('$d'))],
              onChanged: (value) => setState(() => _day = value!),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.cancel)),
        FilledButton(
          onPressed: () => Navigator.pop(context, NepaliDateTime(_year, _month, _day).toDateTime()),
          child: Text(l10n.ok),
        ),
      ],
    );
  }
}
