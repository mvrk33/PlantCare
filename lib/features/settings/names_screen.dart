import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/species.dart';
import '../../state/species.dart';
import '../../ui/parts.dart';
import '../../ui/pictures.dart';

/// Lets the user choose which names of plants come first.
class NamesScreen extends ConsumerStatefulWidget {
  const NamesScreen({super.key});

  @override
  ConsumerState<NamesScreen> createState() => _NamesScreenState();
}

class _NamesScreenState extends ConsumerState<NamesScreen> {
  late var _names = ref.read(plantNamesProvider).value ?? const PlantNames();
  var _saving = false;

  void _choose(NameLanguage? language, {bool? isInScript}) => setState(
    () => _names = PlantNames(
      language: language,
      isInScript: isInScript ?? _names.isInScript,
    ),
  );

  Future<void> _done() async {
    if (_saving) return;
    setState(() => _saving = true);
    final names = ref.read(plantNamesProvider.notifier);
    final saved = await tryTo(
      ScaffoldMessenger.of(context),
      () => names.choose(_names.language, isInScript: _names.isInScript),
    );
    if (!mounted) return;
    if (saved) {
      Navigator.pop(context);
    } else {
      setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final example = ref
        .watch(speciesProvider)
        .value
        ?.byId('ocimum-tenuiflorum');
    final language = _names.language;
    final own = example?.nameIn(language);
    return PopScope(
      canPop: !_saving,
      child: Scaffold(
        body: SafeArea(
          bottom: false,
          child: ListView(
            padding: const EdgeInsets.only(bottom: 16),
            children: [
              const TopRow(title: 'Plant names'),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                child: Text(
                  'Names in this language come first. The English and the Latin '
                  'name stand below, and the search finds them all.',
                  style: text.bodySmall,
                ),
              ),
              TitledCard(
                title: 'Language',
                children: [
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final one in NameLanguage.values)
                        Pill(
                          text: '${one.title}  ${one.own}',
                          isChosen: one == language,
                          onTap: () => _choose(one),
                        ),
                      Pill(
                        text: 'English only',
                        isChosen: language == null,
                        onTap: () => _choose(null),
                      ),
                    ],
                  ),
                ],
              ),
              if (language != null)
                TitledCard(
                  title: 'Written in',
                  children: [
                    ChoiceRow([
                      (
                        text: 'English letters',
                        tooltip: null,
                        icon: null,
                        isChosen: !_names.isInScript,
                        onTap: () => _choose(language, isInScript: false),
                      ),
                      (
                        text: language.own,
                        tooltip: '${language.title} letters',
                        icon: null,
                        isChosen: _names.isInScript,
                        onTap: () => _choose(language, isInScript: true),
                      ),
                    ]),
                  ],
                ),
              if (example != null)
                SoftCard(
                  child: Row(
                    children: [
                      PlantPicture(
                        name: example.name,
                        picture: example.picture,
                        example: example.photo?.asset,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              own == null ? example.name : _names.of(example),
                              style: text.titleSmall,
                            ),
                            Text(_names.others(example), style: text.bodySmall),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: FilledButton(
              onPressed: _saving ? null : _done,
              child: const Text('Save'),
            ),
          ),
        ),
      ),
    );
  }
}
