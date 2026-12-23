/// Local calendar date helpers (never converted through UTC).
/// Stored as ISO-8601 date strings: YYYY-MM-DD.
class LocalDate {
  LocalDate._();

  static String today([DateTime? now]) {
    final dt = (now ?? DateTime.now()).toLocal();
    return format(dt);
  }

  static String format(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static DateTime parse(String isoDate) {
    final parts = isoDate.split('-');
    if (parts.length != 3) {
      throw FormatException('Invalid local date: $isoDate');
    }
    return DateTime(
      int.parse(parts[0]),
      int.parse(parts[1]),
      int.parse(parts[2]),
    );
  }

  static String addDays(String isoDate, int delta) {
    final dt = parse(isoDate);
    return format(DateTime(dt.year, dt.month, dt.day + delta));
  }

  /// Range end_date rule: start + N - 1.
  static String rangeEndDate(String startDate, int days) {
    if (days < 1) {
      throw ArgumentError.value(days, 'days', 'Range length must be >= 1');
    }
    return addDays(startDate, days - 1);
  }

  static bool isInRange(String date, String startDate, String? endDate) {
    if (date.compareTo(startDate) < 0) return false;
    if (endDate != null && date.compareTo(endDate) > 0) return false;
    return true;
  }

  /// Returns Mon..Sun local dates for the week containing [isoDate].
  static List<String> weekDates(String isoDate) {
    final dt = parse(isoDate);
    final monday = DateTime(dt.year, dt.month, dt.day - (dt.weekday - 1));
    return List.generate(7, (i) => format(DateTime(monday.year, monday.month, monday.day + i)));
  }

  static String shortLabel(String isoDate) {
    final dt = parse(isoDate);
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return '${weekdays[dt.weekday - 1]}, ${months[dt.month - 1]} ${dt.day}';
  }

  static String weekdayInitial(String isoDate) {
    final dt = parse(isoDate);
    const labels = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    return labels[dt.weekday - 1];
  }
}
