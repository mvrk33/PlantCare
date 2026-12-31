import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/photo_files.dart';
import '../data/reminder_scheduler.dart';
import '../domain/calendar_day.dart';
import '../domain/garden.dart';
import '../domain/outlook.dart';
import '../domain/pictures.dart';
import '../domain/plant_voice.dart';
import 'outlook.dart';
import 'providers.dart';

export '../data/reminder_scheduler.dart' show ReminderNote, ReminderStatus;

final reminderSchedulerProvider = Provider<ReminderScheduler>(
  (ref) => const PlatformReminderScheduler(),
);

final class ReminderSettings {
  const ReminderSettings({
    this.isOn,
    this.minuteOfDay = 8 * 60,
    this.isPlain = false,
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
      isPlain: stored['plain'] == true,
      answeredOn: answered is String ? CalendarDay.tryParse(answered) : null,
    );
  }

  /// Null until the user was asked.
  final bool? isOn;
  final int minuteOfDay;

  /// Only numbers and names, instead of what plants say.
  final bool isPlain;

  /// So that no other question follows on the same day.
  final CalendarDay? answeredOn;

  Map<String, Object?> toStored() => {
    'on': isOn,
    'minute': minuteOfDay,
    'plain': isPlain,
    'answered': answeredOn?.toString(),
  };

  ReminderSettings change({
    bool? isOn,
    int? minuteOfDay,
    bool? isPlain,
    CalendarDay? answeredOn,
  }) => ReminderSettings(
    isOn: isOn ?? this.isOn,
    minuteOfDay: minuteOfDay ?? this.minuteOfDay,
    isPlain: isPlain ?? this.isPlain,
    answeredOn: answeredOn ?? this.answeredOn,
  );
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
    await _save(
      (await future).change(isOn: isOn, answeredOn: ref.read(todayProvider)),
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

  Future<void> setTime(int minuteOfDay) async =>
      _save((await future).change(minuteOfDay: minuteOfDay));

  Future<void> setPlain({required bool isPlain}) async =>
      _save((await future).change(isPlain: isPlain));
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
  final photos = ref.watch(photoFilesProvider);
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
      ...settings.isPlain
          ? [for (final day in days) noteOf(garden, day)]
          : _spoken(garden, days, settings.minuteOfDay < 12 * 60, photos),
      ReminderNote(
        day: today + reminderDays,
        title: 'How is everyone? 🌿',
        text: 'Open PlantCare once, so that your plants can keep in touch.',
        line: 'Open PlantCare once, so that your plants can keep in touch.',
        picture: Pictures.pot,
      ),
    ],
  );
});

/// Each day another plant speaks for those that wait.
List<ReminderNote> _spoken(
  Garden garden,
  List<OutlookDay> days,
  bool isMorning,
  PhotoFiles photos,
) {
  final notes = <ReminderNote>[];
  CalendarDay? since;
  CalendarDay? before;
  for (final day in days) {
    // Waiting goes on for as long as no day is left out.
    if (before == null || day.day.since(before) > 1) since = day.day;
    before = day.day;
    final words = plantWords(
      garden,
      day,
      waitingSince: since!,
      isMorning: isMorning,
    );
    final speaker = _faceOf(words.plant, photos);
    notes.add(
      ReminderNote(
        day: day.day,
        title: words.title,
        text: words.text,
        line: words.line,
        photo: speaker.photo,
        picture: speaker.picture,
        others: [
          for (final plant in words.others.take(4)) _faceOf(plant, photos),
        ],
        more: switch (words.others.length) {
          0 => null,
          1 => '${words.others.single.name}, too',
          <= 4 => 'too, please',
          final count => 'and ${count - 4} more',
        },
      ),
    );
  }
  return notes;
}

ReminderFace _faceOf(Plant plant, PhotoFiles photos) => (
  photo: switch (plant.cover) {
    final cover? => photos.pathOf(cover.thumbnail),
    null => null,
  },
  picture: Pictures.of(plant),
);

/// A single one, with the face of [plant].
ReminderNote noteFrom(
  Plant plant,
  PhotoFiles photos,
  CalendarDay day,
  String title,
  String text,
) => ReminderNote(
  day: day,
  title: title,
  text: text,
  line: text,
  photo: _faceOf(plant, photos).photo,
  picture: Pictures.of(plant),
);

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
              '${note.day} ${note.title} ${note.text} ${note.photo} '
                  '${note.picture} ${note.others}',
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
          hidden: 'Your plants have a message',
          later: 'In 3 hours',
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
