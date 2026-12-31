import 'dart:convert';

import 'package:flutter/services.dart';

import '../domain/calendar_day.dart';

/// The path of a photo, or one of `assets/pictures`.
typedef ReminderFace = ({String? photo, String picture});

/// One notification, ready to be shown while the app is closed.
final class ReminderNote {
  const ReminderNote({
    required this.day,
    required this.title,
    required this.text,
    this.line,
    this.photo,
    this.picture,
    this.others = const [],
    this.more,
  });

  final CalendarDay day;
  final String title;
  final String text;

  /// What stands on the coloured card, where the others are seen and not named.
  /// Null for a plain reminder without a card.
  final String? line;

  /// Who speaks: the path of a photo, or one of `assets/pictures`.
  final String? photo;
  final String? picture;

  /// The faces of the others, and the words beside them.
  final List<ReminderFace> others;
  final String? more;

  Map<String, Object?> get _said => {
    'title': title,
    'text': text,
    'line': line,
    'photo': photo,
    'picture': picture,
    'others': [
      for (final face in others) {'photo': face.photo, 'picture': face.picture},
    ],
    'more': more,
  };
}

/// [allowed] is false when the phone blocks notifications of this app.
/// [stopped] means that it does not let the app work in the background.
typedef ReminderStatus = ({bool allowed, bool stopped, String maker});

/// Hands reminders to the phone, which shows them without the app.
abstract interface class ReminderScheduler {
  Future<ReminderStatus> status();

  /// Asks the user to allow notifications. The phone may refuse to ask again.
  Future<void> ask();

  /// Replaces everything that was planned.
  Future<void> replace(
    List<ReminderNote> notes, {
    required int minuteOfDay,
    required String channel,
    required String hidden,
    required String later,
  });

  /// Takes back everything, also what is on the screen.
  Future<void> clear();

  /// Sends one in about a minute, the same way as a real one.
  Future<void> test(ReminderNote note, {required String channel});

  /// Opens the phone's settings for notifications, or for the whole app.
  Future<void> openSettings({bool ofApp = false});
}

class PlatformReminderScheduler implements ReminderScheduler {
  const PlatformReminderScheduler();

  static const _channel = MethodChannel('plantcare/reminders');

  @override
  Future<ReminderStatus> status() async {
    final reply = await _channel.invokeMapMethod<String, Object?>('status');
    return (
      allowed: reply?['allowed'] == true,
      stopped: reply?['stopped'] == true,
      maker: '${reply?['maker'] ?? ''}',
    );
  }

  @override
  Future<void> ask() => _channel.invokeMethod('ask');

  @override
  Future<void> replace(
    List<ReminderNote> notes, {
    required int minuteOfDay,
    required String channel,
    required String hidden,
    required String later,
  }) => _channel.invokeMethod(
    'replace',
    jsonEncode({
      'channel': channel,
      'hidden': hidden,
      'later': later,
      'items': [
        for (final note in notes)
          {
            'id': note.day.number,
            'day': '${note.day}',
            'minute': minuteOfDay,
            // It is of no use on the day after.
            'until': '${note.day}',
            ...note._said,
          },
      ],
    }),
  );

  @override
  Future<void> clear() => _channel.invokeMethod('clear');

  @override
  Future<void> test(ReminderNote note, {required String channel}) => _channel
      .invokeMethod('test', jsonEncode({...note._said, 'channel': channel}));

  @override
  Future<void> openSettings({bool ofApp = false}) =>
      _channel.invokeMethod('openSettings', ofApp);
}
