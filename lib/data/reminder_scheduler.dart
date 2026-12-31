import 'dart:convert';

import 'package:flutter/services.dart';

import '../domain/calendar_day.dart';

/// One notification, ready to be shown while the app is closed.
final class ReminderNote {
  const ReminderNote({
    required this.day,
    required this.title,
    required this.text,
  });

  final CalendarDay day;
  final String title;
  final String text;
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
  });

  /// Takes back everything, also what is on the screen.
  Future<void> clear();

  /// Sends one in about a minute, the same way as a real one.
  Future<void> test({
    required String title,
    required String text,
    required String channel,
  });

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
  }) => _channel.invokeMethod(
    'replace',
    jsonEncode({
      'channel': channel,
      'hidden': hidden,
      'items': [
        for (final note in notes)
          {
            'id': note.day.number,
            'day': '${note.day}',
            'minute': minuteOfDay,
            // It is of no use on the day after.
            'until': '${note.day}',
            'title': note.title,
            'text': note.text,
          },
      ],
    }),
  );

  @override
  Future<void> clear() => _channel.invokeMethod('clear');

  @override
  Future<void> test({
    required String title,
    required String text,
    required String channel,
  }) => _channel.invokeMethod('test', {
    'title': title,
    'text': text,
    'channel': channel,
  });

  @override
  Future<void> openSettings({bool ofApp = false}) =>
      _channel.invokeMethod('openSettings', ofApp);
}
