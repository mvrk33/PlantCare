import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/water_quality.dart';
import '../../state/water.dart';
import '../../ui/care_facts.dart';
import '../../ui/parts.dart';
import '../../ui/theme.dart';
import '../../ui/words.dart';

/// Asks which water there is at home, so that the app can say which plants
/// like it.
class WaterScreen extends ConsumerStatefulWidget {
  const WaterScreen({super.key});

  @override
  ConsumerState<WaterScreen> createState() => _WaterScreenState();
}

class _WaterScreenState extends ConsumerState<WaterScreen> {
  final _tds = TextEditingController();
  WaterKind? _kind;
  String? _problem;

  @override
  void initState() {
    super.initState();
    final now = ref.read(homeWaterProvider).value;
    _kind = now?.kind;
    _tds.text = '${now?.tds ?? ''}';
  }

  @override
  void dispose() {
    _tds.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final kind = _kind;
    final tds = int.tryParse(_tds.text);
    if (kind == null) {
      setState(() => _problem = 'Choose your water first.');
      return;
    }
    if (kind != WaterKind.pure && (tds ?? 0) > HomeWater.mostTds) {
      setState(() => _problem = 'That is more than any well has. Check it.');
      return;
    }
    await ref
        .read(homeWaterProvider.notifier)
        .choose(HomeWater(kind, tds: kind == WaterKind.pure ? null : tds));
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final c = PlantColours.of(context);
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 16),
          children: [
            const TopRow(title: 'Your water'),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: Text(
                'Some plants take salty bore water, others get brown tips. '
                'Tell the app what you have, and it says which water suits '
                'each plant.',
                style: text.bodySmall,
              ),
            ),
            TitledCard(
              title: 'What do you mostly water with?',
              children: [
                ChoiceRow([
                  for (final (kind, icon) in const [
                    (WaterKind.tap, Icons.water_outlined),
                    (WaterKind.bore, Icons.water_drop_outlined),
                    (WaterKind.pure, Icons.cloud_outlined),
                  ])
                    (
                      text: kind.title,
                      tooltip: null,
                      icon: icon,
                      isChosen: _kind == kind,
                      onTap: () => setState(() {
                        _kind = kind;
                        _problem = null;
                      }),
                    ),
                ]),
                if (_kind != null && _kind != WaterKind.pure) ...[
                  const SizedBox(height: 16),
                  TextField(
                    controller: _tds,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(5),
                    ],
                    decoration: const InputDecoration(
                      labelText: 'TDS, if you know it',
                      suffixText: 'mg/l or ppm',
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'A small TDS meter shows it, and so does whoever services '
                    'your water purifier. '
                    '${_kind == WaterKind.bore ? 'Without it, the app counts bore water as rather salty.' : 'Without it, the app counts tap water as low in salt.'}',
                    style: text.bodySmall,
                  ),
                ],
                if (_problem != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        _problem!,
                        style: TextStyle(color: c.problem),
                      ),
                    ),
                  ),
              ],
            ),
            TitledCard(
              title: 'Good to know',
              children: [
                CareNote(
                  Icons.speed_outlined,
                  'Up to 450 suits every plant. Up to about 1000 suits many, '
                  'and up to 2000 only those that take salt.',
                  title: 'TDS',
                  colour: c.water,
                ),
                const CareNote(
                  Icons.shower_outlined,
                  'Salt stays behind in a pot. Once a month, pour much water '
                  'through and let it run out below.',
                  title: 'Wash it out',
                ),
                const CareNote(
                  Icons.blender_outlined,
                  'Half bore water and half rain or RO water has about half '
                  'the salt.',
                  title: 'Mix',
                ),
                CareNote(
                  Icons.warning_amber_rounded,
                  'A water softener swaps lime for sodium, which plants like '
                  'even less. Sea water harms them all.',
                  title: 'Not this',
                  colour: c.problem,
                ),
              ],
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            8,
            16,
            12 + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: FilledButton(onPressed: _save, child: const Text('Save')),
        ),
      ),
    );
  }
}
