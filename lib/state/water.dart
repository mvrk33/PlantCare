import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/water_quality.dart';
import 'providers.dart';

/// The water at home. Null until the user has told.
final homeWaterProvider = AsyncNotifierProvider<HomeWaterKeeper, HomeWater?>(
  HomeWaterKeeper.new,
);

class HomeWaterKeeper extends AsyncNotifier<HomeWater?> {
  static const _key = 'homeWater';

  @override
  Future<HomeWater?> build() async {
    final stored = await ref.watch(deviceMemoryProvider).read(_key);
    if (stored is! Map) return null;
    final kind = WaterKind.values.asNameMap()[stored['kind']];
    final tds = stored['tds'];
    return kind == null ? null : HomeWater(kind, tds: tds is int ? tds : null);
  }

  Future<void> choose(HomeWater water) async {
    state = AsyncData(water);
    await ref.read(deviceMemoryProvider).write(_key, {
      'kind': water.kind.name,
      'tds': water.tds,
    });
  }
}
