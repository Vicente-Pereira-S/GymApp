/// Previous week plus current week, Monday to Sunday.
///
/// Uses calendar arithmetic instead of adding 24-hour durations, because days
/// with a clock change last 23 or 25 hours.
List<DateTime> buildTwoWeekDates(DateTime today) {
  final int firstDay = today.day - (today.weekday - DateTime.monday) - 7;

  return List.generate(
    14,
    (index) => DateTime(today.year, today.month, firstDay + index),
  );
}
