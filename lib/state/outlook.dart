import 'dart:isolate';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/calendar_day.dart';
import '../domain/outlook.dart';
import 'providers.dart';

/// Runs work beside the app, so that no page has to wait for it. Tests run it
/// at once.
typedef RunApart = Future<T> Function<T>(T Function() work);

final runApartProvider = Provider<RunApart>(
  (ref) =>
      <T>(work) => Isolate.run(work),
);

/// The care days until the end of the month after the next one.
final outlookProvider =
    FutureProvider.autoDispose<Map<CalendarDay, OutlookDay>>((ref) async {
      final garden = await ref.watch(gardenProvider.future);
      final preferences = garden.preferencesFor(
        await ref.watch(preferencesProvider.future),
      );
      final today = ref.watch(todayProvider);
      final items = garden.careItems(today);
      final days = CalendarDay(today.year, today.month + 3, 1).since(today);
      final found = await ref.watch(runApartProvider)(
        () => outlook(
          items: items,
          today: today,
          preferences: preferences,
          days: days,
        ),
      );
      return {for (final day in found) day.day: day};
    });
