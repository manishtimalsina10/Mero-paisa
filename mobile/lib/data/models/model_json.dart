/// Small JSON helpers shared by the data models.
///
/// Timestamps are stored as ISO-8601 UTC strings; calendar dates (a
/// transaction's day) as `yyyy-MM-dd` with no time zone.
library;

String toIsoUtc(DateTime value) => value.toUtc().toIso8601String();

DateTime parseUtc(Object? value) => DateTime.parse(value as String).toUtc();

DateTime? parseUtcOrNull(Object? value) => value == null ? null : parseUtc(value);

String toIsoDate(DateTime value) =>
    '${value.year.toString().padLeft(4, '0')}-'
    '${value.month.toString().padLeft(2, '0')}-'
    '${value.day.toString().padLeft(2, '0')}';

/// Parses `yyyy-MM-dd` (or a full ISO timestamp) to a local date at midnight.
DateTime parseIsoDate(Object? value) {
  final parsed = DateTime.parse(value as String);
  return DateTime(parsed.year, parsed.month, parsed.day);
}

/// Strips the time from [value], keeping the local calendar day.
DateTime dateOnly(DateTime value) => DateTime(value.year, value.month, value.day);

T enumByName<T extends Enum>(List<T> values, Object? name, T fallback) =>
    values.firstWhere((v) => v.name == name, orElse: () => fallback);
