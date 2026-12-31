import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/garden.dart';
import '../../domain/water_quality.dart';
import '../../state/providers.dart';
import '../../state/species.dart';
import '../../state/water.dart';
import '../../ui/care_facts.dart';
import '../../ui/parts.dart';
import '../../ui/theme.dart';
import '../../ui/words.dart';

/// Which can to fill for whom, before the round begins. Nothing when all of
/// them take the same water.
class WaterGroups extends ConsumerWidget {
  const WaterGroups(this.view, {super.key});

  final TodayView view;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final library = ref.watch(speciesProvider).value;
    final home = ref.watch(homeWaterProvider);
    if (library == null || home.isLoading) return const SizedBox();
    final plants = <Plant, WaterNeeds?>{
      for (final care in view.asked)
        if (!care.isAnswered)
          if (view.garden.care(care.id) case (final plant, _))
            plant: library.of(plant)?.waterNeeds,
    };
    final c = PlantColours.of(context);
    final water = home.value;
    if (water == null) {
      // Only asked when the answer changes something.
      final isPicky = plants.values.any(
        (needs) =>
            needs != null &&
            (needs.salt == SaltTolerance.sensitive || needs.avoid.isNotEmpty),
      );
      if (!isPicky) return const SizedBox();
      return SoftCard(
        padding: EdgeInsets.zero,
        child: ActionRow(
          icon: Icons.water_drop_outlined,
          title: 'Which water do you have?',
          about:
              'Bore, tap or RO: some plants of today are choosy, and the app '
              'can sort them for you',
          onTap: () => context.push('/water'),
        ),
      );
    }
    final groups = <WaterFit, List<String>>{};
    for (final MapEntry(key: plant, value: needs) in plants.entries) {
      final fit = fitOf(needs ?? const WaterNeeds(), water);
      (groups[fit] ??= []).add(plant.name);
    }
    if (groups.keys.every((fit) => fit == WaterFit.fine) ||
        // Of what nobody knows, there is nothing to sort.
        groups.keys.every((fit) => fit == WaterFit.unsure)) {
      return const SizedBox();
    }
    return TitledCard(
      title: 'Which water for whom',
      children: [
        for (final fit in WaterFit.values.reversed)
          if (groups[fit] case final names?)
            CareNote(
              fit == WaterFit.purer
                  ? Icons.cloud_outlined
                  : Icons.water_drop_outlined,
              names.join(', '),
              title: '${fit.canFor(water)}:',
              colour: fit == WaterFit.purer ? c.leaf : c.water,
            ),
      ],
    );
  }
}
