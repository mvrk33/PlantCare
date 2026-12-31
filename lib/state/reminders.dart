import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/reminder_scheduler.dart';
import '../domain/calendar_day.dart';
import '../domain/garden.dart';
import '../domain/outlook.dart';
import 'outlook.dart';
import 'providers.dart';

export '../data/reminder_scheduler.dart' show ReminderStatus;

final reminderSchedulerProvider = Provider<ReminderScheduler>(
  (ref) => const PlatformReminderScheduler(),
);

final class ReminderSettings {
  const ReminderSettings({
    this.isOn,
    this.minuteOfDay = 8 * 60,
    this.answeredOn,
  });

  /// Never fails. What cannot be read is as if it had never been.
  factory ReminderSettings.fromStored(Object? stored) {
    if (stored is! Map) return const ReminderSettings();
    final isOn = stored['on'];
    final minute = stored['minute'];
    final answered = stored['answered'];
    return ReminderSettings(
      isOn: isOn is bool ? isOn : null,
      minuteOfDay: minute is int && minute >= 0 && minute < 24 * 60
          ? minute
          : 8 * 60,
      answeredOn: answered is String ? CalendarDay.tryParse(answered) : null,
    );
  }

  /// Null until the user was asked.
  final bool? isOn;
  final int minuteOfDay;

  /// So that no other question follows on the same day.
  final CalendarDay? answeredOn;

  Map<String, Object?> toStored() => {
    'on': isOn,
    'minute': minuteOfDay,
    'answered': answeredOn?.toString(),
  };
}

final reminderSettingsProvider =
    AsyncNotifierProvider<ReminderSettingsNotifier, ReminderSettings>(
      ReminderSettingsNotifier.new,
    );

class ReminderSettingsNotifier extends AsyncNotifier<ReminderSettings> {
  static const _key = 'reminders';

  @override
  Future<ReminderSettings> build() async => ReminderSettings.fromStored(
    await ref.watch(deviceMemoryProvider).read(_key),
  );

  Future<void> _save(ReminderSettings settings) async {
    state = AsyncData(settings);
    await ref.read(deviceMemoryProvider).write(_key, settings.toStored());
  }

  /// Asks for the permission as well when it is turned on.
  Future<void> turn({required bool isOn}) async {
    final now = await future;
    await _save(
      ReminderSettings(
        isOn: isOn,
        minuteOfDay: now.minuteOfDay,
        answeredOn: ref.read(todayProvider),
      ),
    );
    if (isOn) {
      try {
        await ref.read(reminderSchedulerProvider).ask();
      } on PlatformException {
        // The page about reminders says that they are blocked.
      } on MissingPluginException {
        return;
      }
      ref.invalidate(reminderStatusProvider);
    }
  }

  Future<void> setTime(int minuteOfDay) async {
    final now = await future;
    await _save(
      ReminderSettings(
        isOn: now.isOn,
        minuteOfDay: minuteOfDay,
        answeredOn: now.answeredOn,
      ),
    );
  }
}

/// What stands in the way of reminders. Null where there are none.
final reminderStatusProvider = FutureProvider.autoDispose<ReminderStatus?>((
  ref,
) async {
  try {
    return await ref.watch(reminderSchedulerProvider).status();
  } on PlatformException {
    return null;
  } on MissingPluginException {
    return null;
  }
});

/// How many days ahead reminders are planned. After that comes one last one,
/// or the phone would fall silent without a word.
const reminderDays = 14;

/// Everything the phone needs to know about reminders, or null for none.
typedef ReminderPlan = ({int minuteOfDay, List<ReminderNote> notes});

final reminderPlanProvider = FutureProvider<ReminderPlan?>((ref) async {
  final settings = await ref.watch(reminderSettingsProvider.future);
  if (settings.isOn != true) return null;
  final garden = await ref.watch(gardenProvider.future);
  final preferences = garden.preferencesFor(
    await ref.watch(preferencesProvider.future),
  );
  final today = ref.watch(todayProvider);
  final items = garden.careItems(today);
  if (items.isEmpty) return null;
  final days = await ref.watch(runApartProvider)(
    () => waiting(
      items: items,
      today: today,
      preferences: preferences,
      days: reminderDays,
    ),
  );
  return (
    minuteOfDay: settings.minuteOfDay,
    notes: [
      for (final day in days) noteOf(garden, day),
      ReminderNote(
        day: today + reminderDays,
        title: 'How are your plants?',
        text: 'Open PlantCare, so that it can go on reminding you.',
      ),
    ],
  );
});

/// Which plants, by room in walking order, and by name within a room.
ReminderNote noteOf(Garden garden, OutlookDay day) {
  const most = 6;
  final rooms = <String, List<String>>{};
  for (final id in day.ids) {
    if (garden.care(id) case (final plant, _)) {
      (rooms[garden.space(plant.spaceId)?.name ?? ''] ??= []).add(plant.name);
    }
  }
  var left = most;
  final parts = <String>[];
  for (final MapEntry(key: room, value: names) in rooms.entries) {
    if (left == 0) break;
    final shown = (names..sort()).take(left);
    left -= shown.length;
    parts.add(room.isEmpty ? shown.join(', ') : '$room: ${shown.join(', ')}');
  }
  final more = day.ids.length - most;
  return ReminderNote(
    day: day.day,
    title: day.ids.length == 1
        ? '1 plant to look after'
        : '${day.ids.length} plants to look after',
    text: '${parts.join('. ')}${more > 0 ? ' and $more more' : ''}',
  );
}

/// Tells the phone what changed. Watched as long as the app is open.
final reminderKeeperProvider = Provider<void>((ref) {
  String? told;
  ref.listen(reminderPlanProvider, fireImmediately: true, (_, next) async {
    if (next is! AsyncData<ReminderPlan?>) return;
    final plan = next.value;
    final all = plan == null
        ? ''
        : [
            plan.minuteOfDay,
            for (final note in plan.notes)
              '${note.day} ${note.title} ${note.text}',
          ].join('\n');
    if (all == told) return;
    told = all;
    final scheduler = ref.read(reminderSchedulerProvider);
    try {
      if (plan == null) {
        await scheduler.clear();
      } else {
        await scheduler.replace(
          plan.notes,
          minuteOfDay: plan.minuteOfDay,
          channel: 'Daily reminder',
          hidden: 'Plants to look after',
        );
      }
    } on PlatformException {
      // Tried again with the next change, or when the app starts.
      told = null;
    } on MissingPluginException {
      return;
    }
  });
});
