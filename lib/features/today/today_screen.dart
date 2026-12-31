import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/care_planner.dart';
import '../../domain/garden.dart';
import '../../state/providers.dart';
import '../../ui/parts.dart';
import '../../ui/theme.dart';
import '../../ui/words.dart';
import 'care_row.dart';
import 'notices.dart';
import 'today_hero.dart';
import 'water_groups.dart';
import 'week_strip.dart';

class TodayScreen extends ConsumerWidget {
  const TodayScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    body: switch (ref.watch(todayViewProvider)) {
      AsyncData(:final value) => _Body(value),
      AsyncError(:final error) => ProblemPage(
        error: error,
        onRetry: () => ref
          ..invalidate(gardenProvider)
          ..invalidate(preferencesProvider),
      ),
      _ => const SizedBox(),
    },
  );
}

class _Body extends StatefulWidget {
  const _Body(this.view);

  final TodayView view;

  @override
  State<_Body> createState() => _BodyState();
}

class _BodyState extends State<_Body> {
  final _scroll = ScrollController();

  /// Whether the picture has gone, so that words would pass under the clock.
  var _isPastPicture = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      final isPast = _scroll.offset > 230;
      if (isPast != _isPastPicture) setState(() => _isPastPicture = isPast);
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final view = widget.view;
    final garden = view.garden;
    final hasPlants = garden.plants.any(
      (plant) => plant.status == PlantStatus.alive,
    );
    final conflicts = [
      for (final conflict in view.plan.conflicts)
        for (final id in conflict.ids)
          if (garden.care(id) case (final plant, _))
            '${plant.name} needs care ${conflict.day == view.today ? 'today' : 'on ${weekdayName(conflict.day.weekday)}'}. '
                'Your days do not cover it.',
    ];
    final rooms = <String, List<PlannedCare>>{};
    for (final care in view.round?.care ?? const <PlannedCare>[]) {
      if (care.reason == PlanReason.withWatering) continue;
      (rooms[care.room] ??= []).add(care);
    }
    final daily = [
      for (final care in view.plan.daily)
        if (care.reason != PlanReason.withWatering) care,
    ];

    final list = ListView(
      controller: _scroll,
      padding: EdgeInsets.only(bottom: roomBelow(context)),
      children: [
        TodayHero(view),
        // The page, over the end of the picture.
        Transform.translate(
          offset: const Offset(0, -28),
          child: Container(
            padding: const EdgeInsets.only(top: 20),
            decoration: BoxDecoration(
              color: PlantColours.of(context).page,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(32),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: hasPlants
                  ? [
                      for (final text in conflicts)
                        SoftCard(
                          child: Row(
                            children: [
                              const Icon(Icons.event_busy_outlined),
                              const SizedBox(width: 12),
                              Expanded(child: Text(text)),
                            ],
                          ),
                        ),
                      SectionTitle(
                        'This week',
                        trailing: TextButton(
                          onPressed: () => context.push('/calendar'),
                          child: const Text('Calendar'),
                        ),
                      ),
                      WeekStrip(view),
                      WaterGroups(view),
                      if (daily.isNotEmpty)
                        _Room(title: 'Every day', care: daily, view: view),
                      for (final MapEntry(key: id, value: care)
                          in rooms.entries)
                        _Room(
                          title: garden.space(id)?.name ?? 'No space yet',
                          care: care,
                          view: view,
                        ),
                      if (view.next.isNotEmpty) ...[
                        const SectionTitle('Coming up'),
                        for (final round in view.next.take(3))
                          _NextRound(round: round, view: view),
                      ],
                      Notices(view),
                    ]
                  : [
                      EmptyPage(
                        picture: 'seedling',
                        title: 'Add your first plant',
                        text: 'Start with a name. We’ll help you decide when to water.',
                        action: Column(
                          children: [
                            FilledButton.icon(
                              onPressed: () => context.push('/plant/new'),
                              icon: const Icon(Icons.local_florist_outlined),
                              label: const Text('Add a plant'),
                            ),
                            const SizedBox(height: 8),
                            TextButton(
                              onPressed: () => context.push('/restore'),
                              child: const Text('Restore a backup'),
                            ),
                          ],
                        ),
                      ),
                    ],
            ),
          ),
        ),
      ],
    );
    return Stack(
      children: [
        list,
        if (_isPastPicture)
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: MediaQuery.paddingOf(context).top,
            child: ColoredBox(color: PlantColours.of(context).page),
          ),
      ],
    );
  }
}

/// The plants of one room, on one card.
class _Room extends ConsumerWidget {
  const _Room({required this.title, required this.care, required this.view});

  final String title;
  final List<PlannedCare> care;
  final TodayView view;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final open = [
      for (final one in care)
        if (!one.isAnswered) one,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(
          title,
          trailing: open.length < 2
              ? null
              : TextButton(
                  onPressed: () => waterAll(context, ref, view, open),
                  child: Text(
                    open.length == care.length ? 'All watered' : 'Rest watered',
                  ),
                ),
        ),
        SoftCard(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: [
              for (final (index, one) in care.indexed) ...[
                if (index > 0) const Divider(indent: 16, endIndent: 16),
                Semantics(
                  container: true,
                  key: ValueKey(one.id),
                  child: CareRow(care: one, view: view),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _NextRound extends StatelessWidget {
  const _NextRound({required this.round, required this.view});

  final CareRound round;
  final TodayView view;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final names = {
      for (final care in round.care)
        if (view.garden.care(care.id) case (final plant, _)) plant.name,
    };
    final days = round.day.since(view.today);
    return SoftCard(
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${dayWords(round.day, view.today)}, '
                  '${count(names.length, 'plant', 'plants')}',
                  style: text.titleSmall,
                ),
                Text(names.join(', '), style: text.bodySmall),
              ],
            ),
          ),
          const SizedBox(width: 12),
          // Said by the day already.
          ExcludeSemantics(
            child: Column(
              children: [
                Text(
                  '$days',
                  style: text.headlineMedium!.copyWith(
                    height: 1.1,
                    color: PlantColours.of(context).leaf,
                  ),
                ),
                Text(days == 1 ? 'day' : 'days', style: text.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
