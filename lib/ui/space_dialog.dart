import 'package:material_ui/material_ui.dart';

import '../domain/garden.dart';
import 'words.dart';

typedef SpaceDraft = ({String name, SpaceKind kind});

/// Null if it was cancelled.
Future<SpaceDraft?> askForSpace(BuildContext context, {Space? space}) =>
    showDialog<SpaceDraft>(
      context: context,
      builder: (_) => _SpaceDialog(space),
    );

class _SpaceDialog extends StatefulWidget {
  const _SpaceDialog(this.space);

  final Space? space;

  @override
  State<_SpaceDialog> createState() => _SpaceDialogState();
}

class _SpaceDialogState extends State<_SpaceDialog> {
  late final _name = TextEditingController(text: widget.space?.name);
  late var _kind = widget.space?.kind ?? SpaceKind.indoor;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _save() {
    final name = _name.text.trim();
    if (name.isNotEmpty) Navigator.pop(context, (name: name, kind: _kind));
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.space == null ? 'New space' : 'Change space'),
    scrollable: true,
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          controller: _name,
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            labelText: 'Name',
            hintText: 'Balcony',
          ),
          onSubmitted: (_) => _save(),
        ),
        const SizedBox(height: 8),
        RadioGroup<SpaceKind>(
          groupValue: _kind,
          onChanged: (kind) => setState(() => _kind = kind!),
          child: Column(
            children: [
              for (final kind in SpaceKind.values)
                RadioListTile(
                  value: kind,
                  contentPadding: EdgeInsets.zero,
                  title: Text(kind.title),
                ),
            ],
          ),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      ValueListenableBuilder(
        valueListenable: _name,
        builder: (_, text, _) => FilledButton(
          onPressed: text.text.trim().isEmpty ? null : _save,
          child: const Text('Save'),
        ),
      ),
    ],
  );
}
