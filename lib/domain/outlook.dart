import 'calendar_day.dart';
import 'care_history.dart';
import 'care_planner.dart';

/// The care of one day that has not come yet.
final class OutlookDay {
  const OutlookDay(this.day, this.ids, {required this.isEstimate});

  final CalendarDay day;

  /// Ids of [CareItem]s, without fertiliser.
  final List<String> ids;

  /// Beyond what the planner really plans.
  final bool isEstimate;
}

List<String> _asked(Iterable<PlannedCare> care) => [
  for (final one in care)
    if (one.reason != PlanReason.withWatering) one.id,
];

/// The state of [item] once today's answer counts, as if a new day began.
CareItem _settled(CareItem item, {CareState? state}) => CareItem(
  id: item.id,
  room: item.room,
  factor: item.factor,
  within: item.within,
  rule: item.now == null ? item.rule : item.ruleNow ?? item.rule,
  morning: state ?? item.now ?? item.morning,
);

/// The rounds of the next [days] days. The first eight are the plan itself.
/// What follows is what would be planned if everybody did each round in time,
/// so it is only an estimate.
List<OutlookDay> outlook({
  required List<CareItem> items,
  required CalendarDay today,
  required PlanPreferences preferences,
  required int days,
}) {
  final found = <OutlookDay>[];
  final end = today + days;
  final plan = planCare(items: items, today: today, preferences: preferences);
  final last = <String, CalendarDay>{};
  void take(CareRound round, {required bool isEstimate}) {
    final ids = _asked(round.care);
    for (final care in round.care) {
      if (!care.isAnswered) last[care.id] = round.day;
    }
    if (ids.isNotEmpty) {
      found.add(OutlookDay(round.day, ids, isEstimate: isEstimate));
    }
  }

  for (final round in plan.rounds) {
    take(round, isEstimate: false);
  }
  var from = today + planHorizon;
  while (from < end) {
    final next = planCare(
      today: from,
      preferences: preferences,
      items: [
        for (final item in items)
          _settled(
            item,
            state: switch (last[item.id]) {
              final day? => CareState(since: item.morning.since, last: day),
              null => null,
            },
          ),
      ],
    );
    // Only the first, as the one after it can still change.
    final round = next.rounds.firstOrNull;
    if (round == null) {
      from += planHorizon;
      continue;
    }
    if (!(round.day < end)) break;
    take(round, isEstimate: true);
    from = round.day + 1;
  }
  return found;
}

/// What waits on each of the next [days] days when nobody does anything until
/// then. This is what reminders speak of, as the phone shows them without the
/// app. The first is today.
List<OutlookDay> waiting({
  required List<CareItem> items,
  required CalendarDay today,
  required PlanPreferences preferences,
  required int days,
}) {
  final found = <OutlookDay>[];
  for (var i = 0; i < days; i++) {
    final day = today + i;
    final plan = planCare(
      today: day,
      preferences: preferences,
      items: i == 0 ? items : [for (final item in items) _settled(item)],
    );
    final round = plan.rounds.firstOrNull;
    final ids = _asked(
      [
        ...plan.daily,
        if (round != null && round.day == day) ...round.care,
      ].where((care) => !care.isAnswered),
    );
    if (ids.isNotEmpty) found.add(OutlookDay(day, ids, isEstimate: false));
  }
  return found;
}
