import 'package:material_ui/material_ui.dart';

import '../domain/species.dart';
import 'theme.dart';

/// Chooses the language that plants have names in, beside English.
class LanguageMenu extends StatelessWidget {
  const LanguageMenu({
    required this.language,
    required this.onChosen,
    super.key,
  });

  final NameLanguage? language;
  final ValueChanged<NameLanguage?> onChosen;

  @override
  Widget build(BuildContext context) {
    final c = PlantColours.of(context);
    // It stands beside a title, where there is little room for larger words.
    // A menu does not tell when null is chosen, so it gets the names.
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: PopupMenuButton<String>(
        tooltip: 'Names in another language',
        initialValue: language?.name ?? '',
        onSelected: (name) => onChosen(NameLanguage.values.asNameMap()[name]),
        itemBuilder: (_) => [
          for (final one in NameLanguage.values)
            PopupMenuItem(
              value: one.name,
              child: Text('${one.own}  ${one.title}'),
            ),
          const PopupMenuItem(value: '', child: Text('English only')),
        ],
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: c.soft,
            borderRadius: BorderRadius.circular(24),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.translate, size: 18, color: c.text),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  language?.own ?? 'Language',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
