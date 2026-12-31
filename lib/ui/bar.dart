import 'package:material_ui/material_ui.dart';

import 'theme.dart';

typedef BarItem = ({IconData icon, String label});

/// Floats above the page, with a plus in the middle.
class PlantBar extends StatelessWidget {
  const PlantBar({
    required this.items,
    required this.chosen,
    required this.onChosen,
    required this.onPlus,
    super.key,
  });

  /// Four, two on each side.
  final List<BarItem> items;
  final int chosen;
  final ValueChanged<int> onChosen;
  final VoidCallback onPlus;

  @override
  Widget build(BuildContext context) {
    final c = PlantColours.of(context);
    Widget item(int index) => Expanded(
      child: Semantics(
        button: true,
        selected: index == chosen,
        child: Material(
          color: index == chosen ? c.chosen : c.card,
          borderRadius: BorderRadius.circular(22),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => onChosen(index),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    items[index].icon,
                    size: 26,
                    color: index == chosen ? c.leaf : c.quietText,
                  ),
                  const SizedBox(height: 3),
                  Text(
                    items[index].label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall!.copyWith(
                      fontSize: 12.5,
                      color: index == chosen ? c.text : c.quietText,
                      fontWeight: index == chosen
                          ? FontWeight.w700
                          : FontWeight.w400,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    // There is no room for larger words in a bar.
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.15,
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: 10),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Container(
              margin: const EdgeInsets.fromLTRB(14, 0, 14, 5),
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                color: c.card,
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: c.line),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.10),
                    blurRadius: 24,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Row(
                children: [
                  item(0),
                  item(1),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    child: Material(
                      color: c.plus,
                      borderRadius: BorderRadius.circular(20),
                      clipBehavior: Clip.antiAlias,
                      child: IconButton(
                        tooltip: 'Add a plant',
                        constraints: const BoxConstraints.tightFor(
                          width: 54,
                          height: 54,
                        ),
                        icon: Icon(Icons.add, color: c.onLeaf, size: 28),
                        onPressed: onPlus,
                      ),
                    ),
                  ),
                  item(2),
                  item(3),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
