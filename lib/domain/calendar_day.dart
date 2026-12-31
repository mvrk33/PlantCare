/// A day without a time, so that travel and clock changes cannot move care.
final class CalendarDay implements Comparable<CalendarDay> {
  const CalendarDay.fromNumber(this.number);

  CalendarDay(int year, int month, int day)
    : number =
          DateTime.utc(year, month, day).millisecondsSinceEpoch ~/ _dayLength;

  /// The day that [moment] falls on, in the time zone it is written in.
  CalendarDay.of(DateTime moment) : this(moment.year, moment.month, moment.day);

  /// Reads `2026-12-31`. Null if that is no real day.
  static CalendarDay? tryParse(String text) {
    final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(text);
    if (match == null) return null;
    final day = CalendarDay(
      int.parse(match[1]!),
      int.parse(match[2]!),
      int.parse(match[3]!),
    );
    return day.toString() == text ? day : null;
  }

  static const _dayLength = Duration.millisecondsPerDay;

  /// Days since 1 January 1970.
  final int number;

  DateTime get _utc =>
      DateTime.fromMillisecondsSinceEpoch(number * _dayLength, isUtc: true);

  int get year => _utc.year;
  int get month => _utc.month;
  int get dayOfMonth => _utc.day;

  /// 1 is Monday and 7 is Sunday, as in [DateTime.weekday].
  int get weekday => (number + 3) % 7 + 1;

  CalendarDay operator +(int days) => CalendarDay.fromNumber(number + days);

  /// Days from [other] until this day.
  int since(CalendarDay other) => number - other.number;

  bool operator <(CalendarDay other) => number < other.number;
  bool operator >(CalendarDay other) => number > other.number;

  @override
  int compareTo(CalendarDay other) => number.compareTo(other.number);

  @override
  bool operator ==(Object other) =>
      other is CalendarDay && other.number == number;

  @override
  int get hashCode => number.hashCode;

  @override
  String toString() {
    final day = _utc;
    String pad(int value, int length) => value.toString().padLeft(length, '0');
    return '${pad(day.year, 4)}-${pad(day.month, 2)}-${pad(day.day, 2)}';
  }
}
