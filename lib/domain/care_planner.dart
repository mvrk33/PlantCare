import 'dart:math' as math;

import 'calendar_day.dart';
import 'care_history.dart';
import 'care_rule.dart';

/// What matters more: fewer care days, or care close to the ideal day.
enum Closeness {
  fewerDays(2),
  balanced(4),
  idealDays(16);

  const Closeness(this.weight);

  final double weight;
}

final class PlanPreferences {
  const PlanPreferences({
    this.closeness = Closeness.balanced,
    this.blockedWeekdays = const {},
    this.roomOrder = const [],
    this.isGrouped = true,
  });

  final Closeness closeness;

  /// Days without time for plants. Avoided, but never at a plant's cost.
  final Set<int> blockedWeekdays;

  /// The way through the home. Rooms that are not listed come last.
  final List<String> roomOrder;

  /// False puts everything on its ideal day.
  final bool isGrouped;
}

/// One kind of care for one plant.
final class CareItem {
  const CareItem({
    required this.id,
    required this.rule,
    required this.morning,
    this.now,
    this.ruleNow,
    this.room = '',
    this.factor = 1,
    this.within,
  });

  final String id;
  final CareRule rule;

  /// The state before anything was entered today. It decides today's round, so
  /// that finishing one plant never adds or removes another.
  final CareState morning;

  /// The state after an answer today. Null as long as there is none.
  final CareState? now;

  /// What the rule became through that answer. [rule] stays as it was this
  /// morning, or a lesson learned could take the plant out of today's round.
  final CareRule? ruleNow;

  final String room;
  final double factor;

  /// The id of the watering this belongs to, such as for fertiliser. It then
  /// never causes a watering or a care day of its own.
  final String? within;
}

/// Why care stands on its day.
enum PlanReason {
  daily,
  firstTime,
  fixedDay,
  usualDay,
  early,
  late,
  overdue,

  /// Postponed to this day, or checked again after moist soil.
  askedFor,
  withWatering,
}

final class PlannedCare {
  const PlannedCare({
    required this.id,
    required this.room,
    required this.day,
    required this.window,
    required this.reason,
    this.isAnswered = false,
  });

  final String id;
  final String room;
  final CalendarDay day;

  /// Its latest day tells how long it can wait.
  final CareWindow window;
  final PlanReason reason;
  final bool isAnswered;

  @override
  String toString() => '$day $id ${reason.name}';
}

final class CareRound {
  const CareRound(this.day, this.care);

  final CalendarDay day;

  /// By room, in walking order.
  final List<PlannedCare> care;
}

/// Care that falls on a blocked day because no other day would do.
final class CareConflict {
  const CareConflict(this.day, this.ids);

  final CalendarDay day;
  final List<String> ids;
}

final class CarePlan {
  const CarePlan({
    required this.daily,
    required this.rounds,
    required this.conflicts,
  });

  /// Today's part of what is needed every day.
  final List<PlannedCare> daily;
  final List<CareRound> rounds;
  final List<CareConflict> conflicts;
}

/// How many days are really planned.
const planHorizon = 8;
const _sessionCost = 1.5;
const _roomCost = 0.6;
const _blockedCost = 1e6;

/// Early care overwaters, so it costs more than late care.
const _earlyCost = 1.5;

/// Plans the next eight days. The same input always gives the same plan.
///
/// See docs/SCHEDULING_ENGINE.md.
CarePlan planCare({
  required List<CareItem> items,
  required CalendarDay today,
  PlanPreferences preferences = const PlanPreferences(),
}) {
  final byId = {for (final item in items) item.id: item};
  if (byId.length != items.length) {
    throw ArgumentError.value(items, 'items', 'ids must be different');
  }
  bool isWithin(CareItem item) =>
      item.within != null &&
      byId.containsKey(item.within) &&
      byId[item.within]!.within == null;

  // In one order, so that the order of the input cannot matter.
  final sorted = [...items]..sort((a, b) => a.id.compareTo(b.id));
  final daily = <CareItem>[];
  final grouped = <CareItem>[];
  final attached = <CareItem>[];
  for (final item in sorted) {
    if (isWithin(item)) {
      attached.add(item);
    } else if (item.rule.isDaily(factor: item.factor)) {
      daily.add(item);
    } else {
      grouped.add(item);
    }
  }

  final end = today.number + planHorizon;
  final search = _Search(preferences);
  final morning = [for (final item in grouped) _Task(item, item.morning)];
  var days = search.run(morning, today.number, end);

  if (grouped.any((item) => item.now != null)) {
    // Today's round stays as it was. Only what follows is planned again.
    final chosen = days.isNotEmpty && days.first.day == today.number
        ? days.first
        : null;
    final inRound = {...?chosen?.tasks.map((picked) => picked.task.item.id)};
    final later = [
      for (final item in grouped)
        if (item.now case final now?)
          _Task(item, now, rule: item.ruleNow)
        else if (inRound.contains(item.id))
          _Task(item, CareState(since: item.morning.since, last: today))
        else
          _Task(item, item.morning),
    ];
    days = [?chosen, ...search.run(later, today.number + 1, end)];
  }

  final roomRank = {
    for (final (index, room) in preferences.roomOrder.indexed) room: index,
  };
  int byRoom(PlannedCare a, PlannedCare b) {
    final last = roomRank.length;
    final byRank = (roomRank[a.room] ?? last).compareTo(
      roomRank[b.room] ?? last,
    );
    if (byRank != 0) return byRank;
    final byName = a.room.compareTo(b.room);
    return byName != 0 ? byName : a.id.compareTo(b.id);
  }

  PlannedCare planned(CareItem item, int day, CareWindow window, bool first) {
    final on = CalendarDay.fromNumber(day);
    return PlannedCare(
      id: item.id,
      room: item.room,
      day: on,
      window: window,
      reason: _reason(item, on, window, isFirst: first, isToday: on == today),
      isAnswered: on == today && item.now != null,
    );
  }

  final dailyToday = [
    for (final item in daily)
      if (item.morning.window(item.rule, factor: item.factor) case final window
          when !(window.earliest > today))
        PlannedCare(
          id: item.id,
          room: item.room,
          day: today,
          window: window,
          reason: window.latest < today ? PlanReason.overdue : PlanReason.daily,
          isAnswered: item.now != null,
        ),
  ];

  final perDay = {
    for (final day in days)
      day.day: [
        for (final picked in day.tasks)
          planned(picked.task.item, day.day, picked.window, picked.isFirst),
      ],
  };
  _attach(attached, perDay, dailyToday, today);

  final conflicts = <CareConflict>[];
  for (final MapEntry(key: day, value: care) in perDay.entries) {
    if (!search.isBlocked(day)) continue;
    var free = day + 1;
    while (search.isBlocked(free) && free < day + 7) {
      free++;
    }
    final ids = [
      for (final one in care)
        if (one.window.latest.number < free) one.id,
    ]..sort();
    if (ids.isNotEmpty) {
      conflicts.add(CareConflict(CalendarDay.fromNumber(day), ids));
    }
  }

  return CarePlan(
    daily: dailyToday..sort(byRoom),
    rounds: [
      for (final MapEntry(key: day, value: care) in perDay.entries)
        CareRound(CalendarDay.fromNumber(day), care..sort(byRoom)),
    ],
    conflicts: conflicts,
  );
}

PlanReason _reason(
  CareItem item,
  CalendarDay day,
  CareWindow window, {
  required bool isFirst,
  required bool isToday,
}) {
  final state = isToday ? item.morning : item.now ?? item.morning;
  if (day > window.latest) return PlanReason.overdue;
  if (isFirst && state.notBefore == day) return PlanReason.askedFor;
  if (item.rule is WeekdayRule) return PlanReason.fixedDay;
  if (isFirst && state.last == null) return PlanReason.firstTime;
  if (day < window.ideal) return PlanReason.early;
  if (day > window.ideal) return PlanReason.late;
  return PlanReason.usualDay;
}

/// Puts fertiliser and the like onto a watering that is planned anyway.
void _attach(
  List<CareItem> items,
  Map<int, List<PlannedCare>> perDay,
  List<PlannedCare> daily,
  CalendarDay today,
) {
  for (final item in items) {
    PlannedCare on(int day, CareWindow window) => PlannedCare(
      id: item.id,
      room: item.room,
      day: CalendarDay.fromNumber(day),
      window: window,
      reason: PlanReason.withWatering,
      isAnswered: day == today.number && item.now != null,
    );
    final morning = item.morning.window(item.rule, factor: item.factor);
    if (daily.any((one) => one.id == item.within)) {
      if (!(morning.ideal > today)) daily.add(on(today.number, morning));
      continue;
    }
    final hosts = [
      for (final MapEntry(key: day, value: care) in perDay.entries)
        if (care.any((one) => one.id == item.within)) day,
    ];
    // Like the round itself, today's part does not change with an answer.
    var window = morning;
    var day = _hostFor(window, hosts);
    if (item.now case final now? when day != today.number) {
      window = now.window(item.ruleNow ?? item.rule, factor: item.factor);
      day = _hostFor(window, [
        for (final host in hosts)
          if (host > today.number) host,
      ]);
    }
    if (day != null) perDay[day]!.add(on(day, window));
  }
}

int? _hostFor(CareWindow window, List<int> hosts) {
  final ideal = window.ideal.number;
  for (final (index, day) in hosts.indexed) {
    if (day < window.earliest.number) continue;
    final next = index + 1 < hosts.length ? hosts[index + 1] : null;
    // Wait for the next watering when that one is closer to ideal.
    if (day < ideal && next != null && next - ideal < ideal - day) continue;
    return day;
  }
  return null;
}

/// An item with its window as plain numbers, which keeps the search fast.
final class _Task {
  _Task(this.item, CareState state, {CareRule? rule})
    : rule = rule ?? item.rule,
      first = state.window(rule ?? item.rule, factor: item.factor) {
    final from = (state.last ?? state.since).number;
    span = math.max(1, first.ideal.number - from);
  }

  final CareItem item;
  final CareRule rule;
  final CareWindow first;
  late final int span;

  final _after = <int, CareWindow>{};

  CareWindow after(int day) => _after[day] ??= rule.after(
    CalendarDay.fromNumber(day),
    factor: item.factor,
  );
}

typedef _Picked = ({_Task task, CareWindow window, bool isFirst});
typedef _Day = ({int day, List<_Picked> tasks});

final class _Search {
  _Search(this.preferences);

  final PlanPreferences preferences;

  bool isBlocked(int day) =>
      preferences.blockedWeekdays.contains(CalendarDay.fromNumber(day).weekday);

  /// Tries every set of care days from [from] until before [end], and gives
  /// back the cheapest.
  List<_Day> run(List<_Task> tasks, int from, int end) {
    if (tasks.isEmpty || from >= end) return const [];
    if (!preferences.isGrouped) return _ungrouped(tasks, from, end);

    final length = end - from;
    final rooms = <String, int>{};
    final roomOf = [
      for (final task in tasks)
        rooms.putIfAbsent(task.item.room, () => rooms.length),
    ];
    final weight = preferences.closeness.weight;
    final blocked = [for (var day = from; day < end; day++) isBlocked(day)];

    double off(int day, int ideal, int span) {
      final distance = (day - ideal) / span;
      return distance < 0 ? _earlyCost * weight * -distance : weight * distance;
    }

    final count = tasks.length;
    final windows = List<CareWindow>.filled(count, tasks.first.first);
    final spans = List<int>.filled(count, 1);
    final lasts = List<int>.filled(count, 0);
    final isFirst = List<bool>.filled(count, true);
    final roomGain = List<double>.filled(rooms.length, 0);
    final roomVisited = List<bool>.filled(rooms.length, false);
    final picks = List<bool>.filled(count, false);

    /// Null if the set would leave a plant beyond its latest day.
    double? evaluate(int set, double limit, List<_Day>? record) {
      for (var i = 0; i < count; i++) {
        windows[i] = tasks[i].first;
        spans[i] = tasks[i].span;
        lasts[i] = tasks[i].first.ideal.number - tasks[i].span;
        isFirst[i] = true;
      }
      var cost = 0.0;
      for (var offset = 0; offset < length; offset++) {
        if (set >> offset & 1 == 0) continue;
        final day = from + offset;
        var nextOffset = offset + 1;
        while (nextOffset < length && set >> nextOffset & 1 == 0) {
          nextOffset++;
        }
        final next = from + nextOffset;

        roomGain.fillRange(0, rooms.length, 0);
        roomVisited.fillRange(0, rooms.length, false);
        var anything = false;
        for (var i = 0; i < count; i++) {
          picks[i] = false;
          final window = windows[i];
          // What is overdue already is due on the first day.
          final latest = math.max(window.latest.number, from);
          if (latest < day) return null;
          if (window.earliest.number > day) continue;
          if (latest < next) {
            picks[i] = true;
            roomVisited[roomOf[i]] = true;
            anything = true;
          } else {
            final gain =
                off(next, window.ideal.number, spans[i]) -
                off(day, window.ideal.number, spans[i]);
            if (gain > 0) roomGain[roomOf[i]] += gain;
          }
        }
        for (var i = 0; i < count; i++) {
          final window = windows[i];
          if (picks[i] || window.earliest.number > day) continue;
          final room = roomOf[i];
          if (!roomVisited[room] && roomGain[room] <= _roomCost) continue;
          if (off(day, window.ideal.number, spans[i]) <
              off(next, window.ideal.number, spans[i])) {
            picks[i] = true;
            anything = true;
          }
        }
        // Nothing to do makes it a day off, which costs nothing.
        if (!anything) continue;
        // Waiting is only for joining up. When every plant is past its ideal
        // day, the round could as well have been a day earlier, and a later
        // one would just mean less water.
        if (offset > 0 &&
            !blocked[offset - 1] &&
            set >> (offset - 1) & 1 == 0) {
          var isAllLate = true;
          for (var i = 0; i < count; i++) {
            if (picks[i] && windows[i].ideal.number >= day) isAllLate = false;
          }
          if (isAllLate) return null;
        }
        cost += _sessionCost + (blocked[offset] ? _blockedCost : 0);

        for (var i = 0; i < count; i++) {
          if (picks[i]) roomVisited[roomOf[i]] = true;
        }
        for (final visited in roomVisited) {
          if (visited) cost += _roomCost;
        }
        final picked = <_Picked>[];
        for (var i = 0; i < count; i++) {
          if (!picks[i]) continue;
          cost += off(day, windows[i].ideal.number, spans[i]);
          if (record != null) {
            picked.add((
              task: tasks[i],
              window: windows[i],
              isFirst: isFirst[i],
            ));
          }
          final window = tasks[i].after(day);
          windows[i] = window;
          spans[i] = window.ideal.number - day;
          lasts[i] = day;
          isFirst[i] = false;
        }
        record?.add((day: day, tasks: picked));
        if (cost >= limit) return null;
      }
      for (var i = 0; i < count; i++) {
        final ideal = windows[i].ideal.number;
        if (math.max(windows[i].latest.number, from) < end) return null;
        // Care still owed at the end counts, or postponing would look free.
        cost +=
            off(math.max(ideal, end), ideal, spans[i]) +
            0.15 * math.max(0, end - lasts[i]) / spans[i];
      }
      return cost;
    }

    var best = 0;
    var bestCost = double.infinity;
    for (var set = 0; set < 1 << length; set++) {
      final cost = evaluate(set, bestCost, null);
      if (cost != null && cost < bestCost - 1e-9) {
        best = set;
        bestCost = cost;
      }
    }
    if (bestCost == double.infinity) {
      throw StateError('Care on every day must always be possible');
    }
    final record = <_Day>[];
    evaluate(best, double.infinity, record);
    return record;
  }

  List<_Day> _ungrouped(List<_Task> tasks, int from, int end) {
    final days = <int, List<_Picked>>{};
    for (final task in tasks) {
      var window = task.first;
      var isFirst = true;
      while (true) {
        final day = _nearestFree(window, from);
        if (day >= end) break;
        days.putIfAbsent(day, () => []).add((
          task: task,
          window: window,
          isFirst: isFirst,
        ));
        window = task.after(day);
        isFirst = false;
      }
    }
    return [
      for (final day in days.keys.toList()..sort())
        (day: day, tasks: days[day]!),
    ];
  }

  /// The ideal day, or the closest one in the window that is not blocked.
  int _nearestFree(CareWindow window, int from) {
    final ideal = math.max(window.ideal.number, from);
    final earliest = math.max(window.earliest.number, from);
    final latest = math.max(window.latest.number, from);
    for (var distance = 0; distance <= latest - earliest; distance++) {
      // Later first: early care overwaters.
      for (final day in [ideal + distance, ideal - distance]) {
        if (day >= earliest && day <= latest && !isBlocked(day)) return day;
      }
    }
    return ideal;
  }
}
