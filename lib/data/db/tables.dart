import 'package:drift/drift.dart';

import '../../domain/calendar_day.dart';
import '../../domain/care_history.dart';
import '../../domain/care_rule.dart';
import '../../domain/garden.dart';

class DayConverter extends TypeConverter<CalendarDay, String> {
  const DayConverter();

  @override
  CalendarDay fromSql(String fromDb) =>
      CalendarDay.tryParse(fromDb) ??
      (throw FormatException('not a day', fromDb));

  @override
  String toSql(CalendarDay value) => value.toString();
}

int nowMillis() => DateTime.now().toUtc().millisecondsSinceEpoch;

/// Ids are made on the phone, and times are UTC milliseconds. Removed rows
/// stay for Undo and go after a while, see `PlantStore.tidy`.
mixin Tracked on Table {
  TextColumn get id => text()();
  IntColumn get createdAt => integer().clientDefault(nowMillis)();
  IntColumn get updatedAt => integer().clientDefault(nowMillis)();
  IntColumn get deletedAt => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  bool get isStrict => true;
}

@DataClassName('SpaceRow')
class Spaces extends Table with Tracked {
  TextColumn get name => text()();
  TextColumn get kind => textEnum<SpaceKind>()();
  IntColumn get sortOrder => integer()();
}

@DataClassName('PlantRow')
@TableIndex(name: 'plants_by_space', columns: {#spaceId})
class Plants extends Table with Tracked {
  TextColumn get spaceId =>
      text().nullable().references(Spaces, #id, onDelete: KeyAction.setNull)();
  TextColumn get name => text()();
  TextColumn get scientificName => text().nullable()();
  TextColumn get acquiredOn => text().map(const DayConverter()).nullable()();
  TextColumn get notes => text().withDefault(const Constant(''))();
  TextColumn get status => textEnum<PlantStatus>()();
  TextColumn get growsIn => textEnum<GrowsIn>()();
  TextColumn get coverPhotoId => text().nullable()();
}

enum RuleMode { weekdays, interval, check }

/// At most one for each plant and kind of care.
@DataClassName('CareRuleRow')
class CareRules extends Table with Tracked {
  TextColumn get plantId =>
      text().references(Plants, #id, onDelete: KeyAction.cascade)();
  TextColumn get care => textEnum<CareKind>()();
  TextColumn get mode => textEnum<RuleMode>()();

  /// One bit for each day. Monday is the lowest.
  IntColumn get weekdays => integer().nullable()();
  IntColumn get minDays => integer().nullable()();
  IntColumn get idealDays => integer().nullable()();
  IntColumn get maxDays => integer().nullable()();
  TextColumn get dryness => textEnum<Dryness>().nullable()();

  /// Where learning begins. What was learned is never stored.
  RealColumn get startDays => real().nullable()();
  TextColumn get startsOn => text().map(const DayConverter())();

  @override
  List<Set<Column<Object>>> get uniqueKeys => [
    {plantId, care},
  ];
}

@DataClassName('CareEventRow')
@TableIndex(name: 'care_events_by_plant', columns: {#plantId, #happenedOn})
class CareEvents extends Table with Tracked {
  TextColumn get plantId =>
      text().references(Plants, #id, onDelete: KeyAction.cascade)();
  TextColumn get care => textEnum<CareKind>()();
  TextColumn get action => textEnum<CareAction>()();
  TextColumn get happenedOn => text().map(const DayConverter())();
  TextColumn get soil => textEnum<Soil>().nullable()();
  TextColumn get postponedTo => text().map(const DayConverter()).nullable()();
}

@DataClassName('PhotoRow')
@TableIndex(name: 'photos_by_plant', columns: {#plantId, #takenOn})
class Photos extends Table with Tracked {
  TextColumn get plantId =>
      text().references(Plants, #id, onDelete: KeyAction.cascade)();
  TextColumn get takenOn => text().map(const DayConverter())();
  TextColumn get file => text()();
  TextColumn get thumbnail => text()();
}

/// Values are JSON, so that a new setting needs no migration.
@DataClassName('SettingRow')
class Settings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column<Object>> get primaryKey => {key};

  @override
  bool get isStrict => true;
}
