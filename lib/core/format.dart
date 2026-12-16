import 'package:intl/intl.dart';

final DateFormat _apiDate = DateFormat('yyyy-MM-dd');
final DateFormat _displayDate = DateFormat('dd-MMM-yyyy');
final DateFormat _apiMonth = DateFormat('yyyy-MM');
final DateFormat _monthLabel = DateFormat('MMMM yyyy');
final DateFormat _weekday = DateFormat('EEEE');

/// 2026-12-15, the form the portal's API takes and returns.
String apiDate(DateTime date) => _apiDate.format(date);

/// 2026-12, for the monthly pages.
String apiMonth(DateTime date) => _apiMonth.format(date);

/// 15-Dec-2026, the way the portal shows dates.
String displayDate(DateTime date) => _displayDate.format(date);

/// "2026-12-15" -> "15-Dec-2026". Anything unreadable is shown as it came.
String displayApiDate(String? value) {
  if (value == null || value.isEmpty) return 'N/A';
  final parsed = DateTime.tryParse(value);
  return parsed == null ? value : _displayDate.format(parsed);
}

/// December 2026
String monthLabel(DateTime date) => _monthLabel.format(date);

/// Monday
String weekdayName(DateTime date) => _weekday.format(date);

/// Midnight of the same day.
DateTime dateOnly(DateTime date) => DateTime(date.year, date.month, date.day);

/// First day of the same month.
DateTime monthStart(DateTime date) => DateTime(date.year, date.month);

/// "2026-12-15" -> DateTime, or null.
DateTime? parseApiDate(String? value) {
  if (value == null || value.isEmpty) return null;
  final parsed = DateTime.tryParse(value);
  return parsed == null ? null : dateOnly(parsed);
}
