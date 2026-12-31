import 'dart:math' as math;

import 'calendar_day.dart';
import 'care_rule.dart';

enum CareAction { done, stillMoist, postponed, skipped }

/// What the soil was like when it was watered.
enum Soil { dry, veryDry }

/// Something a person did or said about one kind of care for one plant.
final class CareEvent {
  const CareEvent.done(this.day, {this.soil})
    : action = CareAction.done,
      until = null;

  /// Checked, and it does not need water yet.
  const CareEvent.stillMoist(this.day)
    : action = CareAction.stillMoist,
      soil = null,
      until = null;

  const CareEvent.postponed(this.day, CalendarDay this.until)
    : action = CareAction.postponed,
      soil = null;

  /// Not needed this time.
  const CareEvent.skipped(this.day)
    : action = CareAction.skipped,
      soil = null,
      until = null;

  final CalendarDay day;
  final CareAction action;
  final Soil? soil;
  final CalendarDay? until;
}

/// Where a plant stands after its history so far.
final class CareState {
  const CareState({required this.since, this.last, this.notBefore});

  /// When the rule began, for care that was never done.
  final CalendarDay since;

  /// The day the clock runs from.
  final CalendarDay? last;

  /// The next check after wet soil, or the day it was postponed to.
  final CalendarDay? notBefore;

  /// The window that is open now or comes next.
  CareWindow window(CareRule rule, {double factor = 1}) {
    final last = this.last;
    final notBefore = this.notBefore;
    final CareWindow window;
    if (last != null) {
      window = rule.after(last, factor: factor);
    } else if (rule is WeekdayRule) {
      window = rule.after(since + -1);
    } else {
      window = CareWindow(since, since, since);
    }
    if (notBefore == null) return window;
    // What a person has decided beats what was worked out.
    return CareWindow(
      notBefore,
      notBefore,
      window.latest > notBefore ? window.latest : notBefore,
    );
  }
}

/// How much one answer changes the rhythm.
const _step = 0.3;

/// Works out the state, and what the plant has taught, from the start.
///
/// Nothing learned is stored on its own, so a corrected entry also corrects
/// what was learned from it. Events after [until] are left out. What began
/// before [learnFrom] keeps the clock right, but teaches nothing.
({CareRule rule, CareState state}) replay(
  CareRule rule,
  Iterable<CareEvent> events, {
  required CalendarDay since,
  CalendarDay? learnFrom,
  CalendarDay? until,
  double factor = 1,
}) {
  final sorted =
      [
        for (final (index, event) in events.indexed)
          if (until == null || !(event.day > until)) (index, event),
      ]..sort((a, b) {
        final byDay = a.$2.day.compareTo(b.$2.day);
        return byDay != 0 ? byDay : a.$1.compareTo(b.$1);
      });

  var current = rule;
  CalendarDay? last;
  CalendarDay? notBefore;
  var wasMoist = false;
  var canLearn = false;

  for (final (_, event) in sorted) {
    switch (event.action) {
      case CareAction.done:
        if (current is CheckRule &&
            canLearn &&
            last != null &&
            !(learnFrom != null && last < learnFrom)) {
          current = _learn(
            current,
            age: event.day.since(last),
            soil: event.soil,
            wasMoist: wasMoist,
            factor: factor,
          );
        }
        last = event.day;
        notBefore = null;
        wasMoist = false;
        canLearn = true;
      case CareAction.stillMoist:
        final days = current is CheckRule ? current.days * factor : 4.0;
        notBefore = event.day + math.max(1, (days / 4).round());
        wasMoist = true;
      case CareAction.postponed:
        notBefore = event.until;
      case CareAction.skipped:
        // The clock starts again although there was no water, so the next
        // number of days says nothing about the soil.
        last = event.day;
        notBefore = null;
        wasMoist = false;
        canLearn = false;
    }
  }
  return (
    rule: current,
    state: CareState(since: since, last: last, notBefore: notBefore),
  );
}

CheckRule _learn(
  CheckRule rule, {
  required int age,
  required Soil? soil,
  required bool wasMoist,
  required double factor,
}) {
  if (soil == null || age < 1) return rule;
  final now = rule.days * factor;
  final target = switch (soil) {
    Soil.veryDry => math.min(now, age * 0.8),
    // Found moist before, so today is close to the real rhythm.
    Soil.dry when wasMoist => age.toDouble(),
    // Dry at the first look: it may have been dry for a while.
    Soil.dry => math.min(now, age.toDouble()),
  };
  return rule.withDays(
    (rule.days + _step * (target - now) / factor).clamp(
      rule.startDays / 3,
      rule.startDays * 3,
    ),
  );
}
