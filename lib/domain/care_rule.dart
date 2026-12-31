import 'dart:math' as math;

import 'calendar_day.dart';

/// How dry the soil should get before the next watering.
///
/// The numbers are starting guesses that still need review. They only decide
/// when to check first; after that the plant's own history counts.
enum Dryness {
  /// Always slightly moist, such as a maidenhair fern.
  moist(firstCheck: 2, early: 0, late: 0),

  /// The top 2 to 3 cm dry, such as most foliage plants.
  surface(firstCheck: 4, early: 0.2, late: 0.2),

  /// Dry about half way down.
  half(firstCheck: 7, early: 0.2, late: 0.3),

  /// Dry all the way, such as cacti. Never checked early.
  full(firstCheck: 12, early: 0, late: 0.4);

  const Dryness({
    required this.firstCheck,
    required this.early,
    required this.late,
  });

  /// Days, at the short end on purpose: too short costs a few checks, too long
  /// leaves the plant dry many times.
  final int firstCheck;

  /// How far care may move, as a part of the ideal number of days.
  final double early;
  final double late;
}

/// The days between which care is fine.
final class CareWindow {
  const CareWindow(this.earliest, this.ideal, this.latest);

  final CalendarDay earliest;
  final CalendarDay ideal;
  final CalendarDay latest;

  @override
  bool operator ==(Object other) =>
      other is CareWindow &&
      other.earliest == earliest &&
      other.ideal == ideal &&
      other.latest == latest;

  @override
  int get hashCode => Object.hash(earliest, ideal, latest);

  @override
  String toString() => '$earliest / $ideal / $latest';
}

/// When a kind of care is needed again.
sealed class CareRule {
  const CareRule();

  /// The window after care on [day]. A [factor] above 1 means that the soil
  /// dries more slowly than usual, for example in a cool season.
  CareWindow after(CalendarDay day, {double factor = 1});

  /// Needed every single day, so it can never be grouped.
  bool isDaily({double factor = 1});
}

/// Fixed days of the week. Never moved.
final class WeekdayRule extends CareRule {
  WeekdayRule(Set<int> weekdays) : weekdays = Set.unmodifiable(weekdays) {
    if (weekdays.isEmpty || weekdays.any((day) => day < 1 || day > 7)) {
      throw ArgumentError.value(weekdays, 'weekdays', 'needs days from 1 to 7');
    }
  }

  /// 1 is Monday and 7 is Sunday.
  final Set<int> weekdays;

  @override
  CareWindow after(CalendarDay day, {double factor = 1}) {
    var next = day + 1;
    while (!weekdays.contains(next.weekday)) {
      next += 1;
    }
    return CareWindow(next, next, next);
  }

  @override
  bool isDaily({double factor = 1}) => weekdays.length == 7;
}

/// Every so many days, with limits the user has set.
final class IntervalRule extends CareRule {
  IntervalRule(this.min, this.ideal, this.max) {
    if (min < 1 || ideal < min || max < ideal) {
      throw ArgumentError('needs 1 <= min <= ideal <= max');
    }
  }

  final int min;
  final int ideal;
  final int max;

  ({int min, int ideal, int max}) _days(double factor) {
    final ideal = math.max(1, (this.ideal * factor).round());
    return (
      min: (min * factor).ceil().clamp(1, ideal),
      ideal: ideal,
      max: math.max(ideal, (max * factor).floor()),
    );
  }

  @override
  CareWindow after(CalendarDay day, {double factor = 1}) {
    final days = _days(factor);
    return CareWindow(day + days.min, day + days.ideal, day + days.max);
  }

  @override
  bool isDaily({double factor = 1}) => _days(factor).max == 1;
}

/// Check the soil, and water only when it is dry enough.
final class CheckRule extends CareRule {
  CheckRule(this.dryness, {double? days, double? startDays})
    : startDays = startDays ?? days ?? dryness.firstCheck.toDouble(),
      days = days ?? startDays ?? dryness.firstCheck.toDouble() {
    if (this.days <= 0 || this.startDays <= 0) {
      throw ArgumentError('days must be above zero');
    }
  }

  final Dryness dryness;

  /// Where learning began, which limits how far it can go.
  final double startDays;

  /// The rhythm known so far, at a factor of 1.
  final double days;

  CheckRule withDays(double days) =>
      CheckRule(dryness, days: days, startDays: startDays);

  ({int min, int ideal, int max}) _days(double factor) {
    final ideal = math.max(1, (days * factor).round());
    return (
      min: math.max(1, (ideal * (1 - dryness.early)).ceil()),
      ideal: ideal,
      max: (ideal * (1 + dryness.late)).floor(),
    );
  }

  @override
  CareWindow after(CalendarDay day, {double factor = 1}) {
    final days = _days(factor);
    return CareWindow(day + days.min, day + days.ideal, day + days.max);
  }

  @override
  bool isDaily({double factor = 1}) => _days(factor).max == 1;
}

/// Joins what changes the drying speed. Many small guesses must not add up to
/// a wild one, so each part and the result have limits.
double dryingFactor({
  double pot = 1,
  double light = 1,
  double season = 1,
  double weather = 1,
}) =>
    (pot.clamp(0.7, 1.3) *
            light.clamp(0.7, 1.3) *
            season.clamp(0.6, 2.0) *
            weather.clamp(0.7, 1.3))
        .clamp(0.5, 2.0);
