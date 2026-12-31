import 'calendar_day.dart';
import 'care_history.dart';
import 'care_planner.dart';
import 'care_rule.dart';

// The names of all values here are saved, so they must never change.

/// Decides later whether rain and weather count.
enum SpaceKind { indoor, covered, outdoor }

enum PlantStatus { alive, givenAway, dead }

/// Decides how soon the soil is looked at first. After that, the plant's own
/// history counts. The numbers are starting guesses, see
/// docs/SCHEDULING_ENGINE.md.
enum GrowsIn {
  pot(1),

  /// Air on all sides, so it dries faster than any other pot.
  hanging(0.6),

  /// Deep roots and much soil.
  ground(1.5),

  /// No soil to look at. It needs fresh water now and then.
  water(1);

  const GrowsIn(this.slowness);

  final double slowness;

  CheckRule firstRule(Dryness dryness) => CheckRule(
    dryness,
    startDays: (dryness.firstCheck * slowness).roundToDouble().clamp(1, 60),
  );
}

enum CareKind { water, feed }

final class Space {
  const Space({
    required this.id,
    required this.name,
    this.kind = SpaceKind.indoor,
  });

  final String id;
  final String name;
  final SpaceKind kind;
}

final class PlantPhoto {
  const PlantPhoto({
    required this.id,
    required this.takenOn,
    required this.file,
    required this.thumbnail,
  });

  final String id;
  final CalendarDay takenOn;

  /// Names in the photo folder.
  final String file;
  final String thumbnail;
}

/// A rule as the user set it, without anything learned. It starts again when
/// it is changed, as a new pot or place has another rhythm.
final class PlantRule {
  const PlantRule({required this.rule, required this.startsOn});

  final CareRule rule;
  final CalendarDay startsOn;
}

final class HistoryEntry {
  const HistoryEntry({
    required this.id,
    required this.care,
    required this.event,
  });

  final String id;
  final CareKind care;
  final CareEvent event;
}

final class Plant {
  const Plant({
    required this.id,
    required this.name,
    this.spaceId,
    this.scientificName,
    this.acquiredOn,
    this.notes = '',
    this.status = PlantStatus.alive,
    this.growsIn = GrowsIn.pot,
    this.rules = const {},
    this.history = const [],
    this.photos = const [],
    this.coverPhotoId,
  });

  final String id;
  final String name;
  final String? spaceId;
  final String? scientificName;
  final CalendarDay? acquiredOn;
  final String notes;
  final PlantStatus status;
  final GrowsIn growsIn;
  final Map<CareKind, PlantRule> rules;

  /// The oldest first.
  final List<HistoryEntry> history;

  /// The newest first.
  final List<PlantPhoto> photos;
  final String? coverPhotoId;

  PlantPhoto? get cover {
    for (final photo in photos) {
      if (photo.id == coverPhotoId) return photo;
    }
    return photos.firstOrNull;
  }

  /// The rule with everything learned so far.
  CareRule? currentRule(CareKind care) => _replay(care)?.rule;

  CalendarDay? lastDone(CareKind care) {
    CalendarDay? last;
    for (final entry in history) {
      final event = entry.event;
      if (entry.care == care &&
          event.action == CareAction.done &&
          (last == null || event.day > last)) {
        last = event.day;
      }
    }
    return last;
  }

  /// The best day to feed it again. Null without a plan.
  CalendarDay? get nextFeed {
    final feed = _replay(CareKind.feed);
    return feed?.state.window(feed.rule).ideal;
  }

  ({CareRule rule, CareState state})? _replay(
    CareKind care, {
    CalendarDay? until,
  }) {
    final own = rules[care];
    if (own == null) return null;
    return replay(
      own.rule,
      [
        for (final entry in history)
          if (entry.care == care) entry.event,
      ],
      since: own.startsOn,
      learnFrom: own.startsOn,
      until: until,
    );
  }

  static String careId(String plantId, CareKind care) =>
      '$plantId/${care.name}';

  List<CareItem> careItems(CalendarDay today) => [
    if (status == PlantStatus.alive)
      for (final care in rules.keys)
        () {
          final morning = _replay(care, until: today + -1)!;
          final isAnswered = history.any(
            (entry) => entry.care == care && entry.event.day == today,
          );
          final now = isAnswered ? _replay(care, until: today) : null;
          return CareItem(
            id: careId(id, care),
            room: spaceId ?? '',
            rule: morning.rule,
            morning: morning.state,
            now: now?.state,
            ruleNow: now?.rule,
            within: care == CareKind.feed ? careId(id, CareKind.water) : null,
          );
        }(),
  ];
}

/// All plants and spaces at one moment.
final class Garden {
  Garden({required this.spaces, required this.plants})
    : _plants = {for (final plant in plants) plant.id: plant},
      _spaces = {for (final space in spaces) space.id: space};

  /// In walking order.
  final List<Space> spaces;

  /// By name.
  final List<Plant> plants;

  final Map<String, Plant> _plants;
  final Map<String, Space> _spaces;

  Plant? plant(String id) => _plants[id];
  Space? space(String? id) => _spaces[id];

  /// The plant and the kind of care that [careId] stands for.
  (Plant, CareKind)? care(String careId) {
    final cut = careId.lastIndexOf('/');
    final plant = _plants[careId.substring(0, cut)];
    if (plant == null) return null;
    return (plant, CareKind.values.byName(careId.substring(cut + 1)));
  }

  List<CareItem> careItems(CalendarDay today) => [
    for (final plant in plants) ...plant.careItems(today),
  ];

  /// With the walking order of the spaces.
  PlanPreferences preferencesFor(PlanPreferences preferences) =>
      PlanPreferences(
        closeness: preferences.closeness,
        blockedWeekdays: preferences.blockedWeekdays,
        isGrouped: preferences.isGrouped,
        roomOrder: [for (final space in spaces) space.id],
      );

  CarePlan plan(CalendarDay today, PlanPreferences preferences) => planCare(
    today: today,
    items: careItems(today),
    preferences: preferencesFor(preferences),
  );
}
