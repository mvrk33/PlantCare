import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../domain/calendar_day.dart';
import '../domain/care_history.dart';
import '../domain/care_planner.dart';
import '../domain/care_rule.dart';
import '../domain/garden.dart';
import '../domain/milestone.dart';
import 'db/app_database.dart';
import 'db/tables.dart';

/// Something to write into the history of a plant.
typedef NewEvent = ({String plantId, CareKind care, CareEvent event});

/// Reads and changes everything about plants.
class PlantStore {
  PlantStore(this._db);

  final AppDatabase _db;

  static String newId() => const Uuid().v7();

  /// How long removed things stay.
  static const keepRemoved = Duration(days: 30);

  // Reading

  /// Everything now, and again after every change.
  Stream<Garden> watchGarden() => _watch(readGarden);

  Stream<PlanPreferences> watchPreferences() => _watch(readPreferences);

  /// Listens before it reads, so that no change is missed in between.
  Stream<T> _watch<T>(Future<T> Function() read) {
    late final StreamController<T> controller;
    StreamSubscription<void>? changes;
    var isReading = false;
    var isStale = false;
    Future<void> load() async {
      isStale = true;
      if (isReading) return;
      isReading = true;
      while (isStale && !controller.isClosed) {
        isStale = false;
        try {
          final value = await read();
          if (!controller.isClosed) controller.add(value);
        } catch (error, stack) {
          if (!controller.isClosed) controller.addError(error, stack);
        }
      }
      isReading = false;
    }

    controller = StreamController(
      onListen: () {
        changes = _db.tableUpdates().listen((_) => load());
        load();
      },
      onCancel: () async {
        await changes?.cancel();
        await controller.close();
      },
    );
    return controller.stream;
  }

  Future<Garden> readGarden() => _db.transaction(() async {
    final spaces =
        await (_db.select(_db.spaces)
              ..where((t) => t.deletedAt.isNull())
              ..orderBy([(t) => OrderingTerm(expression: t.sortOrder)]))
            .get();
    final plants = await (_db.select(
      _db.plants,
    )..where((t) => t.deletedAt.isNull())).get();
    final rules = await (_db.select(
      _db.careRules,
    )..where((t) => t.deletedAt.isNull())).get();
    final events =
        await (_db.select(_db.careEvents)
              ..where((t) => t.deletedAt.isNull())
              ..orderBy([
                (t) => OrderingTerm(expression: t.happenedOn),
                // As they were entered. Times and ids can be the same or out
                // of order within a millisecond, or after a clock change.
                (t) => OrderingTerm(expression: t.rowId),
              ]))
            .get();
    final photos =
        await (_db.select(_db.photos)
              ..where((t) => t.deletedAt.isNull())
              ..orderBy([
                (t) => OrderingTerm.desc(t.takenOn),
                (t) => OrderingTerm.desc(t.rowId),
              ]))
            .get();

    final rulesOf = <String, Map<CareKind, PlantRule>>{};
    for (final row in rules) {
      (rulesOf[row.plantId] ??= {})[row.care] = PlantRule(
        rule: _ruleOf(row),
        startsOn: row.startsOn,
      );
    }
    final historyOf = <String, List<HistoryEntry>>{};
    for (final row in events) {
      (historyOf[row.plantId] ??= []).add(
        HistoryEntry(id: row.id, care: row.care, event: _eventOf(row)),
      );
    }
    final photosOf = <String, List<PlantPhoto>>{};
    for (final row in photos) {
      (photosOf[row.plantId] ??= []).add(
        PlantPhoto(
          id: row.id,
          takenOn: row.takenOn,
          file: row.file,
          thumbnail: row.thumbnail,
        ),
      );
    }
    final spaceIds = {for (final row in spaces) row.id};
    return Garden(
      spaces: [
        for (final row in spaces)
          Space(id: row.id, name: row.name, kind: row.kind),
      ],
      plants:
          [
            for (final row in plants)
              Plant(
                id: row.id,
                name: row.name,
                spaceId: spaceIds.contains(row.spaceId) ? row.spaceId : null,
                scientificName: row.scientificName,
                acquiredOn: row.acquiredOn,
                notes: row.notes,
                status: row.status,
                growsIn: row.growsIn,
                coverPhotoId: row.coverPhotoId,
                rules: rulesOf[row.id] ?? const {},
                history: historyOf[row.id] ?? const [],
                photos: photosOf[row.id] ?? const [],
              ),
          ]..sort((a, b) {
            final byName = a.name.toLowerCase().compareTo(b.name.toLowerCase());
            return byName != 0 ? byName : a.id.compareTo(b.id);
          }),
    );
  });

  static CareRule _ruleOf(CareRuleRow row) => switch (row.mode) {
    RuleMode.weekdays => WeekdayRule({
      for (var day = 1; day <= 7; day++)
        if (row.weekdays! >> (day - 1) & 1 == 1) day,
    }),
    RuleMode.interval => IntervalRule(
      row.minDays!,
      row.idealDays!,
      row.maxDays!,
    ),
    RuleMode.check => CheckRule(row.dryness!, startDays: row.startDays),
  };

  static CareEvent _eventOf(CareEventRow row) => switch (row.action) {
    CareAction.done => CareEvent.done(row.happenedOn, soil: row.soil),
    CareAction.stillMoist => CareEvent.stillMoist(row.happenedOn),
    CareAction.postponed => CareEvent.postponed(
      row.happenedOn,
      row.postponedTo!,
    ),
    CareAction.skipped => CareEvent.skipped(row.happenedOn),
  };

  // Spaces

  Future<String> addSpace(String name, SpaceKind kind) =>
      _db.transaction(() async {
        final last = _db.spaces.sortOrder.max();
        final row = await (_db.selectOnly(
          _db.spaces,
        )..addColumns([last])).getSingle();
        final id = newId();
        await _db
            .into(_db.spaces)
            .insert(
              SpacesCompanion.insert(
                id: id,
                name: name.trim(),
                kind: kind,
                sortOrder: (row.read(last) ?? -1) + 1,
              ),
            );
        return id;
      });

  Future<void> changeSpace(String id, {String? name, SpaceKind? kind}) =>
      (_db.update(_db.spaces)..where((t) => t.id.equals(id))).write(
        SpacesCompanion(
          name: Value.absentIfNull(name?.trim()),
          kind: Value.absentIfNull(kind),
          updatedAt: Value(nowMillis()),
        ),
      );

  Future<void> orderSpaces(List<String> ids) => _db.transaction(() async {
    for (final (index, id) in ids.indexed) {
      await (_db.update(_db.spaces)..where((t) => t.id.equals(id))).write(
        SpacesCompanion(sortOrder: Value(index), updatedAt: Value(nowMillis())),
      );
    }
  });

  /// Its plants go to [moveTo], or stand without a space.
  Future<void> removeSpace(String id, {String? moveTo}) => _db.transaction(
    () async {
      await (_db.update(_db.plants)..where((t) => t.spaceId.equals(id))).write(
        PlantsCompanion(spaceId: Value(moveTo), updatedAt: Value(nowMillis())),
      );
      await (_db.update(_db.spaces)..where((t) => t.id.equals(id))).write(
        SpacesCompanion(
          deletedAt: Value(nowMillis()),
          updatedAt: Value(nowMillis()),
        ),
      );
    },
  );

  // Plants

  Future<bool> addMilestone(String id, Milestone entry) =>
      _db.transaction(() async {
        final plant = _db.select(_db.plants)
          ..where((p) => p.id.equals(id) & p.deletedAt.isNull());
        final notes = (await plant.getSingle()).notes;
        if (notes.split('\n').contains(entry.line)) return false;
        await (_db.update(_db.plants)..where((p) => p.id.equals(id))).write(
          PlantsCompanion(
            notes: Value(notes.isEmpty ? entry.line : '$notes\n${entry.line}'),
            updatedAt: Value(nowMillis()),
          ),
        );
        return true;
      });

  /// Adds or changes a plant together with its rules, all or nothing.
  Future<void> savePlant({
    required String id,
    required String name,
    required Map<CareKind, CareRule> rules,
    required CalendarDay today,
    String? spaceId,
    String? scientificName,
    CalendarDay? acquiredOn,
    String notes = '',
    GrowsIn growsIn = GrowsIn.pot,
    CalendarDay? lastWatered,
  }) => _db.transaction(() async {
    final clean = name.trim();
    if (clean.isEmpty) throw ArgumentError.value(name, 'name', 'is empty');
    final scientific = scientificName?.trim() ?? '';
    final row = PlantsCompanion(
      id: Value(id),
      name: Value(clean),
      spaceId: Value(spaceId),
      scientificName: Value(scientific.isEmpty ? null : scientific),
      acquiredOn: Value(acquiredOn),
      notes: Value(notes.trim()),
      growsIn: Value(growsIn),
      updatedAt: Value(nowMillis()),
    );
    final changed = await (_db.update(
      _db.plants,
    )..where((t) => t.id.equals(id))).write(row);
    if (changed == 0) {
      await _db
          .into(_db.plants)
          .insert(row.copyWith(status: const Value(PlantStatus.alive)));
    }

    final old = {
      for (final rule in await (_db.select(
        _db.careRules,
      )..where((t) => t.plantId.equals(id))).get())
        rule.care: rule,
    };
    for (final care in CareKind.values) {
      final rule = rules[care];
      final before = old[care];
      if (rule == null) {
        if (before != null) {
          await (_db.delete(
            _db.careRules,
          )..where((t) => t.id.equals(before.id))).go();
        }
        continue;
      }
      final CalendarDay startsOn;
      if (before != null && _isSame(_ruleOf(before), rule)) {
        startsOn = before.startsOn;
      } else if (care == CareKind.feed) {
        // One round later, as new soil still has some.
        startsOn = before?.startsOn ?? rule.after(today).ideal;
      } else {
        startsOn = before == null && lastWatered != null ? lastWatered : today;
      }
      await _db
          .into(_db.careRules)
          .insertOnConflictUpdate(
            _rowOf(
              rule,
              id: before?.id ?? newId(),
              plantId: id,
              care: care,
              startsOn: startsOn,
            ),
          );
    }
    if (lastWatered != null) {
      await _insert((
        plantId: id,
        care: CareKind.water,
        event: CareEvent.done(lastWatered),
      ));
    }
  });

  static bool _isSame(CareRule a, CareRule b) => switch ((a, b)) {
    (final WeekdayRule a, final WeekdayRule b) =>
      a.weekdays.length == b.weekdays.length &&
          a.weekdays.containsAll(b.weekdays),
    (final IntervalRule a, final IntervalRule b) =>
      (a.min, a.ideal, a.max) == (b.min, b.ideal, b.max),
    (final CheckRule a, final CheckRule b) =>
      (a.dryness, a.startDays) == (b.dryness, b.startDays),
    _ => false,
  };

  static CareRulesCompanion _rowOf(
    CareRule rule, {
    required String id,
    required String plantId,
    required CareKind care,
    required CalendarDay startsOn,
  }) {
    final base = CareRulesCompanion(
      id: Value(id),
      plantId: Value(plantId),
      care: Value(care),
      startsOn: Value(startsOn),
      updatedAt: Value(nowMillis()),
      weekdays: const Value(null),
      minDays: const Value(null),
      idealDays: const Value(null),
      maxDays: const Value(null),
      dryness: const Value(null),
      startDays: const Value(null),
    );
    return switch (rule) {
      WeekdayRule(:final weekdays) => base.copyWith(
        mode: const Value(RuleMode.weekdays),
        weekdays: Value(
          weekdays.fold<int>(0, (bits, day) => bits | 1 << (day - 1)),
        ),
      ),
      IntervalRule(:final min, :final ideal, :final max) => base.copyWith(
        mode: const Value(RuleMode.interval),
        minDays: Value(min),
        idealDays: Value(ideal),
        maxDays: Value(max),
      ),
      CheckRule(:final dryness, :final startDays) => base.copyWith(
        mode: const Value(RuleMode.check),
        dryness: Value(dryness),
        startDays: Value(startDays),
      ),
    };
  }

  Future<void> setStatus(String plantId, PlantStatus status) =>
      _changePlant(plantId, PlantsCompanion(status: Value(status)));

  Future<void> removePlant(String plantId) =>
      _changePlant(plantId, PlantsCompanion(deletedAt: Value(nowMillis())));

  Future<void> restorePlant(String plantId) =>
      _changePlant(plantId, const PlantsCompanion(deletedAt: Value(null)));

  Future<void> _changePlant(String id, PlantsCompanion change) =>
      (_db.update(_db.plants)..where((t) => t.id.equals(id))).write(
        change.copyWith(updatedAt: Value(nowMillis())),
      );

  // Care

  /// Gives back the ids, for [undo].
  Future<List<String>> record(List<NewEvent> events) => _db.transaction(
    () async => [for (final event in events) await _insert(event)],
  );

  Future<String> _insert(NewEvent entry) async {
    final id = newId();
    final event = entry.event;
    await _db
        .into(_db.careEvents)
        .insert(
          CareEventsCompanion.insert(
            id: id,
            plantId: entry.plantId,
            care: entry.care,
            action: event.action,
            happenedOn: event.day,
            soil: Value(event.soil),
            postponedTo: Value(event.until),
          ),
        );
    return id;
  }

  Future<void> undo(List<String> eventIds) => _setRemoved(eventIds, true);

  /// Brings back what [undo] took away.
  Future<void> redo(List<String> eventIds) => _setRemoved(eventIds, false);

  Future<void> _setRemoved(List<String> eventIds, bool isRemoved) =>
      (_db.update(_db.careEvents)..where((t) => t.id.isIn(eventIds))).write(
        CareEventsCompanion(
          deletedAt: Value(isRemoved ? nowMillis() : null),
          updatedAt: Value(nowMillis()),
        ),
      );

  // Photos

  Future<void> addPhoto(String plantId, PlantPhoto photo) => _db
      .into(_db.photos)
      .insert(
        PhotosCompanion.insert(
          id: photo.id,
          plantId: plantId,
          takenOn: photo.takenOn,
          file: photo.file,
          thumbnail: photo.thumbnail,
        ),
      );

  Future<void> removePhoto(String id) =>
      (_db.update(_db.photos)..where((t) => t.id.equals(id))).write(
        PhotosCompanion(
          deletedAt: Value(nowMillis()),
          updatedAt: Value(nowMillis()),
        ),
      );

  Future<void> setCover(String plantId, String photoId) =>
      _changePlant(plantId, PlantsCompanion(coverPhotoId: Value(photoId)));

  // Preferences

  static const _planKey = 'plan';

  Future<PlanPreferences> readPreferences() async {
    final row = await (_db.select(
      _db.settings,
    )..where((t) => t.key.equals(_planKey))).getSingleOrNull();
    if (row == null) return const PlanPreferences();
    // What is unknown or damaged falls back to the default.
    final Object? json;
    try {
      json = jsonDecode(row.value);
    } on FormatException {
      return const PlanPreferences();
    }
    if (json is! Map<String, Object?>) return const PlanPreferences();
    final blocked = json['blocked'];
    return PlanPreferences(
      closeness:
          Closeness.values.asNameMap()[json['closeness']] ?? Closeness.balanced,
      blockedWeekdays: {
        if (blocked is List)
          for (final day in blocked)
            if (day is int && day >= 1 && day <= 7) day,
      },
      isGrouped: json['grouped'] != false,
    );
  }

  Future<void> savePreferences(PlanPreferences preferences) => _db
      .into(_db.settings)
      .insertOnConflictUpdate(
        SettingsCompanion.insert(
          key: _planKey,
          value: jsonEncode({
            'closeness': preferences.closeness.name,
            'blocked': [...preferences.blockedWeekdays]..sort(),
            'grouped': preferences.isGrouped,
          }),
        ),
      );

  // Tidying up

  /// Forgets what was removed long ago. Gives back the photo files that are
  /// still needed.
  Future<Set<String>> tidy({DateTime? now}) => _db.transaction(() async {
    final limit = (now ?? DateTime.now())
        .toUtc()
        .subtract(keepRemoved)
        .millisecondsSinceEpoch;
    await (_db.delete(
      _db.careEvents,
    )..where((t) => t.deletedAt.isSmallerThanValue(limit))).go();
    await (_db.delete(
      _db.photos,
    )..where((t) => t.deletedAt.isSmallerThanValue(limit))).go();
    await (_db.delete(
      _db.plants,
    )..where((t) => t.deletedAt.isSmallerThanValue(limit))).go();
    await (_db.delete(
      _db.spaces,
    )..where((t) => t.deletedAt.isSmallerThanValue(limit))).go();
    return {
      for (final photo in await _db.select(_db.photos).get()) ...[
        photo.file,
        photo.thumbnail,
      ],
    };
  });
}
