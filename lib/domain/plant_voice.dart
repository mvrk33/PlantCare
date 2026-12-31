import 'calendar_day.dart';
import 'care_rule.dart';
import 'garden.dart';
import 'outlook.dart';

/// What a plant says in a reminder.
///
/// `text` names the [others] as well, and `line` leaves them out.
typedef PlantWords = ({
  Plant plant,
  String title,
  String line,
  String text,
  List<Plant> others,
});

typedef _Line = ({String title, String text});

/// Lets one of the plants that wait speak for all of them.
///
/// The rules for every line:
/// * It never claims to know. The app cannot see whether the soil is dry, so a
///   plant asks for a look and never says that it is thirsty.
/// * It never blames. Nobody is late, sad or forgotten.
/// * Words change every day, and the plants take turns.
PlantWords plantWords(
  Garden garden,
  OutlookDay day, {
  required CalendarDay waitingSince,
  required bool isMorning,
}) {
  final plants =
      [
        for (final id in day.ids)
          if (garden.care(id) case (final plant, _)) plant,
      ]..sort((a, b) {
        final byName = a.name.compareTo(b.name);
        return byName != 0 ? byName : a.id.compareTo(b.id);
      });
  final speaker = plants[day.day.number % plants.length];
  final room = garden.space(speaker.spaceId)?.name;
  final lines = _linesFor(
    speaker,
    room: room,
    count: plants.length,
    waited: day.day.since(waitingSince),
  );
  final waited = day.day.since(waitingSince);
  final line = isMorning && day.day.weekday == 7 && waited < 2
      ? _sundays(speaker.name)[day.day.number ~/ 7 % 3]
      : lines[day.day.number % lines.length];
  final others = [
    for (final plant in plants)
      if (plant != speaker) plant,
  ];
  return (
    plant: speaker,
    title: _keepTogether(line.title),
    line: line.text,
    text: others.isEmpty
        ? line.text
        : '${line.text} '
              '${_andOthers([for (final plant in others) plant.name])}',
    others: others,
  );
}

/// A picture at the end stays on the line of the last word.
String _keepTogether(String title) => title.replaceFirstMapped(
  RegExp(r' ([^\p{L}\p{N}\p{P}\s]\S*)$', unicode: true),
  (match) => '\u00A0${match[1]}',
);

String _andOthers(List<String> names) {
  const most = 3;
  final more = names.length - most;
  return switch (names) {
    [final one] => '$one would like a visit, too.',
    _ when more <= 0 =>
      '${names.take(names.length - 1).join(', ')} and ${names.last} would '
          'like a visit, too.',
    _ =>
      '${names.take(most).join(', ')} and $more more would like a visit, too.',
  };
}

/// For the mornings of three Sundays.
List<_Line> _sundays(String n) => [
  (
    title: 'Slow morning with $n ☕',
    text: 'Coffee for you. For me, maybe a sip. Have a look?',
  ),
  (title: 'Sunday walk? 🚶', text: 'From the sofa to $n and back. It counts.'),
  (
    title: '$n slept well',
    text: 'Good morning! Come and say hello, and look at the water.',
  ),
];

List<_Line> _linesFor(
  Plant plant, {
  required String? room,
  required int count,
  required int waited,
}) {
  final n = plant.name;
  // After a few days, always gentle, and never a joke about it.
  if (waited >= 2) {
    return [
      (title: 'No rush, says $n', text: 'A quick look whenever it suits you.'),
      (title: '$n is still here 🌱', text: 'Got a minute today?'),
      (title: 'Hello again from $n', text: 'Come by when you can.'),
      (title: '$n kept your place', text: 'Whenever you are ready.'),
      (title: 'All calm at $n’s 🍃', text: 'A visit would be lovely.'),
      (
        title: '$n is easy-going',
        text: 'If today suits you, come and have a look.',
      ),
      (title: 'Same spot, says $n 📍', text: 'You know where to find me.'),
    ];
  }
  if (plant.growsIn == GrowsIn.water) {
    return [
      (
        title: 'Fresh water for $n? 💧',
        text: 'Same glass, new water. That is all I ask.',
      ),
      (title: '$n would like a refill', text: 'Fresh from the tap, please.'),
      (
        title: 'Spa day for $n 🛁',
        text: 'Out with the old water, in with the new.',
      ),
      (title: 'Pool service for $n', text: 'The water could do with a change.'),
      (title: '$n here, feet wet', text: 'Time for clean water down here.'),
    ];
  }
  final isCheck = plant.rules[CareKind.water]?.rule is CheckRule;
  return [
    if (count >= 4)
      (
        title: '$count plants, one lap 🚿',
        text: '$n goes first. Ready when you are.',
      ),
    if (room != null)
      (
        title: 'Tiny meeting: $room',
        text: '$n is in the chair. On the agenda: water, maybe.',
      ),
    if (plant.growsIn == GrowsIn.hanging) ...[
      (
        title: '$n is hanging in there 🪴',
        text: 'It dries fast up here. Reach up and feel?',
      ),
      (title: 'Nice view, says $n', text: 'Come up and check on me?'),
    ],
    if (plant.growsIn == GrowsIn.ground)
      (
        title: '$n has put down roots',
        text: 'Is it still moist down here? Dig in a finger.',
      ),
    if (isCheck) ...[
      (
        title: 'Knock knock, it is $n 🚪',
        text: 'Two centimetres down: dry or moist? You tell me.',
      ),
      (
        title: 'Finger test, please ☝️',
        text: '$n here. How does my soil feel today?',
      ),
      (
        title: '$n is waving 👋',
        text: 'Fine, it was the wind. But come and feel my soil?',
      ),
      (
        title: 'A quiz from $n 🤔',
        text: 'Wet, moist or dry? The answer is in the pot.',
      ),
      (
        title: 'News from $n 📰',
        text: 'Still green. More after a quick look at my soil.',
      ),
      (
        title: '$n, room service?',
        text: 'Just checking whether water is on the menu today.',
      ),
      (
        title: 'Got a green thumb? 👍',
        text: 'Lend it to $n for a second, and feel the soil.',
      ),
      (
        title: '$n has a question',
        text: 'Is it water day or not yet? One poke and we know.',
      ),
    ] else ...[
      (
        title: 'It is $n day 🎉',
        text: 'You know the drill: water, admire, done.',
      ),
      (title: 'A sip for $n? 💧', text: 'You planned it. I only pass it on.'),
      (
        title: '$n checked the calendar',
        text: 'It says water. And a compliment, maybe.',
      ),
      (title: 'Cheers, says $n 🥂', text: 'Mine is a water, please.'),
      (
        title: '$n is ready for a drink',
        text: 'It is the day you picked for us.',
      ),
    ],
  ];
}
