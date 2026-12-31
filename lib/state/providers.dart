import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/backup/backups.dart';
import '../data/device_memory.dart';
import '../data/phone_files.dart';
import '../data/photo_files.dart';
import '../data/plant_store.dart';
import '../domain/calendar_day.dart';
import '../domain/care_planner.dart';
import '../domain/garden.dart';

export '../data/photo_files.dart' show UnreadablePhotoException;
export '../data/plant_store.dart' show NewEvent, PlantStore;

/// Both are set when the app starts, once the data is open.
final storeProvider = Provider<PlantStore>(
  (ref) => throw StateError('The data is not open'),
);
final photoFilesProvider = Provider<PhotoFiles>(
  (ref) => throw StateError('The data is not open'),
);

final backupsProvider = Provider<Backups>(
  (ref) => throw StateError('The data is not open'),
);
final deviceMemoryProvider = Provider<DeviceMemory>(
  (ref) => throw StateError('The data is not open'),
);
final phoneFilesProvider = Provider<PhoneFiles>(
  (ref) => const PlatformPhoneFiles(),
);

/// Replaced in tests.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

final todayProvider = NotifierProvider<Today, CalendarDay>(Today.new);

class Today extends Notifier<CalendarDay> {
  Timer? _midnight;

  @override
  CalendarDay build() {
    ref.onDispose(() => _midnight?.cancel());
    return _read();
  }

  CalendarDay _read() {
    final now = ref.read(clockProvider)();
    _midnight?.cancel();
    final next = DateTime(now.year, now.month, now.day + 1);
    // A little later, as a timer may come early.
    _midnight = Timer(
      next.difference(now) + const Duration(seconds: 1),
      refresh,
    );
    return CalendarDay.of(now);
  }

  /// Also called when the app comes back, as timers stop while it sleeps.
  void refresh() => state = _read();
}

final gardenProvider = StreamProvider<Garden>(
  (ref) => ref.watch(storeProvider).watchGarden(),
);

final preferencesProvider = StreamProvider<PlanPreferences>(
  (ref) => ref.watch(storeProvider).watchPreferences(),
);

/// Everything the Today page needs, from one moment.
final class TodayView {
  const TodayView(this.garden, this.plan, this.today);

  final Garden garden;
  final CarePlan plan;
  final CalendarDay today;

  /// Today's round, or null if there is none.
  CareRound? get round =>
      plan.rounds.isNotEmpty && plan.rounds.first.day == today
      ? plan.rounds.first
      : null;

  List<CareRound> get next => [
    for (final round in plan.rounds)
      if (round.day > today) round,
  ];

  /// What is asked today, without fertiliser, which belongs to watering.
  List<PlannedCare> get asked => [
    for (final care in [...plan.daily, ...?round?.care])
      if (care.reason != PlanReason.withWatering) care,
  ];

  /// When [plant] is planned next, after what was answered today. Null without
  /// a rule for watering, and for plants that are gone.
  CalendarDay? nextWater(Plant plant) {
    final id = Plant.careId(plant.id, CareKind.water);
    for (final care in [
      ...plan.daily,
      for (final round in plan.rounds) ...round.care,
    ]) {
      if (care.id == id && !care.isAnswered) return care.day;
    }
    // Further away than the plan goes.
    for (final item in plant.careItems(today)) {
      if (item.id != id) continue;
      final ideal = (item.now ?? item.morning)
          .window(item.ruleNow ?? item.rule)
          .ideal;
      return ideal > today ? ideal : today + 1;
    }
    return null;
  }

  /// What is still open today.
  List<PlannedCare> get open => [
    for (final care in asked)
      if (!care.isAnswered) care,
  ];
}

final todayViewProvider = Provider<AsyncValue<TodayView>>((ref) {
  final garden = ref.watch(gardenProvider);
  final preferences = ref.watch(preferencesProvider);
  final today = ref.watch(todayProvider);
  if (garden case AsyncError(:final error, :final stackTrace)) {
    return AsyncError(error, stackTrace);
  }
  if (preferences case AsyncError(:final error, :final stackTrace)) {
    return AsyncError(error, stackTrace);
  }
  if ((garden.value, preferences.value) case (
    final plants?,
    final preferences?,
  )) {
    return AsyncData(TodayView(plants, plants.plan(today, preferences), today));
  }
  return const AsyncLoading();
});
