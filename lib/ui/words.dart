import 'package:intl/intl.dart';

import '../domain/calendar_day.dart';
import '../domain/care_history.dart';
import '../domain/care_planner.dart';
import '../domain/care_rule.dart';
import '../domain/garden.dart';
import '../domain/species.dart';

DateTime _date(CalendarDay day) =>
    DateTime(day.year, day.month, day.dayOfMonth);

String weekdayName(int weekday) =>
    DateFormat.EEEE().format(DateTime(2024, 1, weekday)); // starts on a Monday

String shortWeekday(int weekday) =>
    DateFormat.E().format(DateTime(2024, 1, weekday));

/// "Today", "Friday" or "12 March 2027", whatever is clear.
String dayWords(CalendarDay day, CalendarDay today) =>
    switch (day.since(today)) {
      0 => 'Today',
      1 => 'Tomorrow',
      -1 => 'Yesterday',
      > 1 && < 7 => weekdayName(day.weekday),
      _ when day.year == today.year => DateFormat('d MMMM').format(_date(day)),
      _ => DateFormat('d MMMM y').format(_date(day)),
    };

/// The same inside a sentence.
String dayInside(CalendarDay day, CalendarDay today) {
  final words = dayWords(day, today);
  return switch (day.since(today)) {
    0 || 1 || -1 => words.toLowerCase(),
    _ => words,
  };
}

/// "tomorrow", "on Friday" or "on 12 March".
String dayAfter(CalendarDay day, CalendarDay today) =>
    switch (day.since(today)) {
      0 || 1 || -1 => dayInside(day, today),
      _ => 'on ${dayInside(day, today)}',
    };

/// "January 2027".
String monthWords(CalendarDay day) => DateFormat('MMMM y').format(_date(day));

/// Where to look when a phone of this [maker] keeps reminders back. The words
/// in its settings differ between versions.
String helpFor(String maker) {
  const start = 'Open the settings of PlantCare and look under Battery. ';
  return switch (maker.toLowerCase()) {
    'samsung' =>
      '${start}Choose Unrestricted. Then make sure that PlantCare is not in '
          'the list of sleeping apps, under Battery in the settings of the '
          'phone.',
    'xiaomi' ||
    'redmi' ||
    'poco' => '${start}Choose No restrictions, and turn on Autostart.',
    'oppo' ||
    'realme' ||
    'oneplus' => '${start}Allow background activity, and turn on Auto launch.',
    'vivo' ||
    'iqoo' => '${start}Allow high background power use, and turn on Autostart.',
    'huawei' || 'honor' =>
      '${start}Under App launch, manage PlantCare by hand and allow all '
          'three.',
    _ => '${start}Choose Unrestricted, and send another test.',
  };
}

/// "Thursday 31 December".
String longDay(CalendarDay day) => DateFormat('EEEE d MMMM').format(_date(day));

String count(int number, String one, String many) =>
    number == 1 ? '1 $one' : '$number $many';

String _list(List<String> words) => words.length < 2
    ? words.join()
    : '${words.take(words.length - 1).join(', ')} and ${words.last}';

String ruleWords(CareRule rule) => switch (rule) {
  WeekdayRule(:final weekdays) when weekdays.length == 7 => 'Every day',
  WeekdayRule(:final weekdays) =>
    'Every ${_list([
      for (final day in [...weekdays]..sort()) weekdayName(day),
    ])}',
  IntervalRule(ideal: 1) => 'Every day',
  IntervalRule(:final ideal) => 'Every $ideal days',
  CheckRule(:final days, :final startDays) when days == startDays =>
    'For now, a check after ${count(days.round() < 1 ? 1 : days.round(), 'day', 'days')}',
  CheckRule(:final days) =>
    'Usually dry after ${count(days.round() < 1 ? 1 : days.round(), 'day', 'days')}',
};

/// Why [care] stands where it does.
String reasonWords(PlannedCare care, CareRule rule, CalendarDay today) {
  final wait = care.window.latest > care.day
      ? ' Can wait until ${dayInside(care.window.latest, today)}.'
      : '';
  return switch (care.reason) {
    PlanReason.daily => 'Every day.',
    PlanReason.firstTime => rule is CheckRule ? 'First check.' : 'First time.',
    PlanReason.fixedDay => '${ruleWords(rule)}.',
    PlanReason.usualDay => '${ruleWords(rule)}.$wait',
    PlanReason.early =>
      '${count(care.window.ideal.since(care.day), 'day', 'days')} early, to '
          'join this round.$wait',
    PlanReason.late =>
      '${count(care.day.since(care.window.ideal), 'day', 'days')} later, to '
          'join this round.$wait',
    PlanReason.overdue =>
      'Waiting since ${dayInside(care.window.latest, today)}.',
    PlanReason.askedFor => 'Time to look again.',
    PlanReason.withWatering => 'Together with the water.',
  };
}

String eventWords(
  HistoryEntry entry,
  CalendarDay today, [
  GrowsIn growsIn = GrowsIn.pot,
]) => switch ((entry.care, entry.event.action)) {
  (CareKind.feed, CareAction.done) => 'Fed',
  (_, CareAction.done) when growsIn == GrowsIn.water => 'Fresh water',
  (_, CareAction.done) => switch (entry.event.soil) {
    Soil.dry => 'Watered, soil was dry',
    Soil.veryDry => 'Watered, soil was very dry',
    null => 'Watered',
  },
  (_, CareAction.stillMoist) => 'Still moist, no water',
  (_, CareAction.postponed) =>
    'Postponed to ${dayInside(entry.event.until!, today)}',
  (_, CareAction.skipped) => 'Skipped',
};

extension DrynessWords on Dryness {
  String get advice => switch (this) {
    Dryness.moist => 'Water before the soil dries out',
    Dryness.surface => 'Water when the top 2 to 3 cm of soil are dry',
    Dryness.half => 'Water when the soil is dry half way down',
    Dryness.full => 'Water when the soil is dry all the way',
  };

  String get title => switch (this) {
    Dryness.moist => 'Always slightly moist',
    Dryness.surface => 'Top 2 to 3 cm dry',
    Dryness.half => 'Dry half way down',
    Dryness.full => 'Dry all the way',
  };

  String get example => switch (this) {
    Dryness.moist => 'Maidenhair fern, fittonia, seedlings',
    Dryness.surface => 'Money plant and most leafy plants',
    Dryness.half => 'Plants that like it rather dry',
    Dryness.full => 'Cacti, succulents, snake plant',
  };
}

extension LightWords on LightLevel {
  String get title => switch (this) {
    LightLevel.low => 'Little light',
    LightLevel.medium => 'Medium light',
    LightLevel.brightIndirect => 'Bright, without direct sun',
    LightLevel.someSun => 'A few hours of sun',
    LightLevel.fullSun => 'Full sun',
  };
}

extension PlaceWords on PlantPlace {
  String get title => switch (this) {
    PlantPlace.indoor => 'Indoors',
    PlantPlace.balcony => 'Balcony',
    PlantPlace.terrace => 'Terrace',
    PlantPlace.garden => 'Garden',
  };
}

extension DangerWords on Danger {
  String get title => switch (this) {
    Danger.toxic => 'Poisonous',
    Danger.mildlyToxic => 'Slightly poisonous',
    Danger.notKnownToxic => 'Not known to be poisonous',
    Danger.unknown => 'Not known, so better keep it away',
  };
}

/// "March to June and October", also around the turn of the year.
String monthsWords(List<int> months) {
  final all = {...months};
  if (all.length == 12) return 'All year';
  String name(int month) => DateFormat.MMMM().format(DateTime(2024, month));
  int before(int month) => month == 1 ? 12 : month - 1;
  int after(int month) => month == 12 ? 1 : month + 1;
  return _list([
    for (final month in all.toList()..sort())
      if (!all.contains(before(month)))
        () {
          var last = month;
          while (all.contains(after(last))) {
            last = after(last);
          }
          return last == month
              ? name(month)
              : '${name(month)} to ${name(last)}';
        }(),
  ]);
}

String sizeWords(int cm) => cm < 100
    ? '$cm cm'
    : '${(cm / 100).toStringAsFixed(cm % 100 < 10 ? 0 : 1)} m';

extension GrowsInWords on GrowsIn {
  String get title => switch (this) {
    GrowsIn.pot => 'Pot',
    GrowsIn.hanging => 'Hanging',
    GrowsIn.ground => 'In the ground',
    GrowsIn.water => 'In water',
  };

  /// Where four stand in a row.
  String get shortTitle => switch (this) {
    GrowsIn.pot => 'Pot',
    GrowsIn.hanging => 'Hanging',
    GrowsIn.ground => 'Ground',
    GrowsIn.water => 'Water',
  };

  /// After "It grows".
  String get formTitle => switch (this) {
    GrowsIn.pot => 'In a pot',
    GrowsIn.hanging => 'Hanging',
    GrowsIn.ground => 'In the ground',
    GrowsIn.water => 'In water',
  };

  String get about => switch (this) {
    GrowsIn.pot => 'On the floor, a shelf or a stand.',
    GrowsIn.hanging => 'Dries faster, so the soil is looked at sooner.',
    GrowsIn.ground =>
      'Dries slowly. Water deeply and not often, but more often in the first '
          'weeks after planting.',
    GrowsIn.water => 'No soil to look at, only fresh water now and then.',
  };
}

extension SpaceKindWords on SpaceKind {
  String get title => switch (this) {
    SpaceKind.indoor => 'Indoors',
    SpaceKind.covered => 'Outdoors, covered',
    SpaceKind.outdoor => 'Outdoors, in the rain',
  };
}
