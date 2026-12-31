import 'calendar_day.dart';

enum MilestoneKind {
  leaf('New leaf'),
  flower('First flower'),
  fruit('First fruit'),
  harvest('Harvest'),
  repot('Repotted'),
  prune('Pruned');

  const MilestoneKind(this.label);
  final String label;
}

/// A readable journal line travels with notes, including on older phones.
final class Milestone {
  const Milestone(this.day, this.kind);

  final CalendarDay day;
  final MilestoneKind kind;

  static const _prefix = '[Milestone] ';
  String get line => '$_prefix$day: ${kind.label}';

  static Milestone? parse(String line) {
    if (!line.startsWith(_prefix)) return null;
    final date = line.substring(_prefix.length).split(':').first;
    final day = CalendarDay.tryParse(date);
    if (day == null) return null;
    for (final kind in MilestoneKind.values) {
      final entry = Milestone(day, kind);
      if (entry.line == line) return entry;
    }
    return null;
  }
}
