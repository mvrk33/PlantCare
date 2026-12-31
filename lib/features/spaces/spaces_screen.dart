import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/garden.dart';
import '../../state/providers.dart';
import '../../ui/parts.dart';
import '../../ui/pictures.dart';
import '../../ui/space_dialog.dart';
import '../../ui/words.dart';

class SpacesScreen extends ConsumerWidget {
  const SpacesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final garden = ref.watch(gardenProvider).value;
    final store = ref.watch(storeProvider);
    final messenger = ScaffoldMessenger.of(context);

    Future<void> add() async {
      final space = await askForSpace(context);
      if (space == null) return;
      await tryTo(messenger, () => store.addSpace(space.name, space.kind));
    }

    Future<void> change(Space space) async {
      final changed = await askForSpace(context, space: space);
      if (changed == null) return;
      await tryTo(
        messenger,
        () =>
            store.changeSpace(space.id, name: changed.name, kind: changed.kind),
      );
    }

    Future<void> remove(Space space) async {
      final plants = garden!.plants
          .where((plant) => plant.spaceId == space.id)
          .length;
      final choice = await showDialog<({String? moveTo})>(
        context: context,
        builder: (context) => SimpleDialog(
          title: Text(
            plants == 0
                ? 'Delete ${space.name}?'
                : 'Where do its ${count(plants, 'plant', 'plants')} go?',
          ),
          children: [
            if (plants > 0)
              for (final other in garden.spaces)
                if (other.id != space.id)
                  SimpleDialogOption(
                    onPressed: () => Navigator.pop(context, (moveTo: other.id)),
                    child: Text(other.name),
                  ),
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, (moveTo: null)),
              child: Text(plants == 0 ? 'Delete' : 'No space for now'),
            ),
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
          ],
        ),
      );
      if (choice == null) return;
      await tryTo(
        messenger,
        () => store.removeSpace(space.id, moveTo: choice.moveTo),
      );
    }

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: garden == null
            ? const SizedBox()
            : ReorderableListView(
                buildDefaultDragHandles: false,
                padding: EdgeInsets.only(bottom: roomBelow(context)),
                proxyDecorator: (child, _, _) =>
                    Material(type: MaterialType.transparency, child: child),
                header: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const PageTitle('Spaces'),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
                      child: Text(
                        garden.spaces.length < 2
                            ? 'A space is a room, a balcony or a corner of '
                                  'the garden.'
                            : 'Drag them into the order in which you walk '
                                  'through them.',
                      ),
                    ),
                  ],
                ),
                footer: NewCard(text: 'New space', onTap: add),
                onReorderItem: (from, to) {
                  final ids = [for (final space in garden.spaces) space.id];
                  ids.insert(to, ids.removeAt(from));
                  tryTo(messenger, () => store.orderSpaces(ids));
                },
                children: [
                  for (final (index, space) in garden.spaces.indexed)
                    _SpaceCard(
                      key: ValueKey(space.id),
                      index: index,
                      space: space,
                      plants: garden.plants
                          .where(
                            (plant) =>
                                plant.spaceId == space.id &&
                                plant.status == PlantStatus.alive,
                          )
                          .length,
                      onChange: () => change(space),
                      onRemove: () => remove(space),
                    ),
                ],
              ),
      ),
    );
  }
}

class _SpaceCard extends StatelessWidget {
  const _SpaceCard({
    required this.index,
    required this.space,
    required this.plants,
    required this.onChange,
    required this.onRemove,
    super.key,
  });

  final int index;
  final Space space;
  final int plants;
  final VoidCallback onChange;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 4, 14),
      onTap: onChange,
      child: Row(
        children: [
          Picture(switch (space.kind) {
            SpaceKind.indoor => 'house',
            SpaceKind.covered => 'window',
            SpaceKind.outdoor => 'house_with_garden',
          }, size: 48),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(space.name, style: text.titleSmall),
                Text(
                  '${count(plants, 'plant', 'plants')} · ${space.kind.title}',
                  style: text.bodySmall,
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Delete ${space.name}',
            icon: const Icon(Icons.delete_outline),
            onPressed: onRemove,
          ),
          ReorderableDragStartListener(
            index: index,
            child: const Padding(
              padding: EdgeInsets.all(12),
              child: Icon(Icons.drag_handle, semanticLabel: 'Drag to move'),
            ),
          ),
        ],
      ),
    );
  }
}
