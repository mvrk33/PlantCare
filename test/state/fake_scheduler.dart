import 'package:plantcare/data/reminder_scheduler.dart';

class FakeScheduler implements ReminderScheduler {
  bool allowed = true;
  bool stopped = false;
  String maker = 'Google';
  final calls = <String>[];

  /// What the phone would show. Null after everything was taken back.
  List<ReminderNote>? notes;
  int? minute;

  @override
  Future<ReminderStatus> status() async =>
      (allowed: allowed, stopped: stopped, maker: maker);

  @override
  Future<void> ask() async => calls.add('ask');

  @override
  Future<void> replace(
    List<ReminderNote> notes, {
    required int minuteOfDay,
    required String channel,
    required String hidden,
    required String later,
  }) async {
    calls.add('replace');
    this.notes = notes;
    minute = minuteOfDay;
  }

  @override
  Future<void> clear() async {
    calls.add('clear');
    notes = null;
  }

  @override
  Future<void> test(ReminderNote note, {required String channel}) async =>
      calls.add('test ${note.title}');

  @override
  Future<void> openSettings({bool ofApp = false}) async =>
      calls.add('settings $ofApp');
}
