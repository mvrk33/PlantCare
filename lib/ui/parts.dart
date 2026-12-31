import 'package:material_ui/material_ui.dart';

import 'pictures.dart';
import 'theme.dart';

/// White, round, with a solid soft edge.
class SoftCard extends StatelessWidget {
  const SoftCard({
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.onTap,
    super.key,
  });

  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = PlantColours.of(context);
    final corners = BorderRadius.circular(Shapes.card);
    // Read apart from the cards around it.
    return Semantics(
      container: true,
      child: Container(
        margin: const EdgeInsets.fromLTRB(Shapes.side, 0, Shapes.side, 12),
        decoration: BoxDecoration(borderRadius: corners, boxShadow: c.edge),
        child: Material(
          color: c.card,
          clipBehavior: Clip.antiAlias,
          borderRadius: corners,
          child: InkWell(
            onTap: onTap,
            child: Padding(padding: padding, child: child),
          ),
        ),
      ),
    );
  }
}

/// A card with a title.
class TitledCard extends StatelessWidget {
  const TitledCard({
    required this.title,
    required this.children,
    this.trailing,
    super.key,
  });

  final String title;
  final List<Widget> children;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => SoftCard(
    // Screen readers go through what is inside one by one.
    child: Semantics(
      explicitChildNodes: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Semantics(
                header: true,
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              ?trailing,
            ],
          ),
          const SizedBox(height: 8),
          ...children,
        ],
      ),
    ),
  );
}

/// A title on the page itself.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {this.trailing, super.key});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 2, 16, 2),
    // The button moves below when both do not fit.
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Semantics(
            header: true,
            child: Text(text, style: Theme.of(context).textTheme.titleLarge),
          ),
        ),
        ?trailing,
      ],
    ),
  );
}

/// The large words at the top of a page of the bar.
class PageTitle extends StatelessWidget {
  const PageTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 12, 20, 10),
    child: Semantics(
      header: true,
      child: Text(text, style: Theme.of(context).textTheme.headlineMedium),
    ),
  );
}

/// Round and white, for the top of a page.
class RoundButton extends StatelessWidget {
  const RoundButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    super.key,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => _Round(
    child: IconButton(
      tooltip: tooltip,
      icon: Icon(icon, color: PlantColours.of(context).text),
      onPressed: onPressed,
    ),
  );
}

class RoundMenu<T> extends StatelessWidget {
  const RoundMenu({
    required this.tooltip,
    required this.items,
    required this.onSelected,
    super.key,
  });

  final String tooltip;
  final List<(T, String)> items;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) => _Round(
    child: PopupMenuButton<T>(
      tooltip: tooltip,
      icon: Icon(Icons.more_vert, color: PlantColours.of(context).text),
      onSelected: onSelected,
      itemBuilder: (_) => [
        for (final (value, text) in items)
          PopupMenuItem(value: value, child: Text(text)),
      ],
    ),
  );
}

class _Round extends StatelessWidget {
  const _Round({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = PlantColours.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: c.edge),
      child: Material(
        color: c.card,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: child,
      ),
    );
  }
}

/// The row at the top of a page that was opened from another one.
class TopRow extends StatelessWidget {
  const TopRow({
    this.title,
    this.isForm = false,
    this.actions = const [],
    super.key,
  });

  final String? title;
  final bool isForm;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
    child: Row(
      children: [
        RoundButton(
          icon: isForm ? Icons.close : Icons.arrow_back,
          tooltip: isForm ? 'Close' : 'Back',
          onPressed: () => Navigator.maybePop(context),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            title ?? '',
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        for (final action in actions) ...[const SizedBox(width: 8), action],
      ],
    ),
  );
}

/// One of a few answers.
class Pill extends StatelessWidget {
  const Pill({
    required this.text,
    required this.isChosen,
    required this.onTap,
    this.tooltip,
    this.icon,
    super.key,
  });

  final String text;
  final bool isChosen;
  final VoidCallback onTap;

  /// The whole word, where [text] is short.
  final String? tooltip;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final c = PlantColours.of(context);
    final front = isChosen ? c.onLeaf : c.text;
    final corners = BorderRadius.circular(14);
    // Looks 40 high, and can be pressed on 48.
    final pill = Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: corners,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Ink(
            decoration: BoxDecoration(
              color: isChosen ? c.leaf : c.card,
              borderRadius: corners,
              border: Border.all(color: isChosen ? c.leaf : c.line, width: 1.5),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 40, minWidth: 48),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (icon != null) ...[
                      Icon(icon, size: 18, color: front),
                      const SizedBox(width: 6),
                    ],
                    Flexible(
                      child: Text(
                        text,
                        style: Theme.of(context).textTheme.labelLarge!
                            .copyWith(color: front),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return Semantics(
      button: true,
      selected: isChosen,
      label: tooltip,
      excludeSemantics: tooltip != null,
      onTap: tooltip == null ? null : onTap,
      child: pill,
    );
  }
}

/// Shows what is chosen, and opens a short list to choose something else.
class PickBox<T extends Object> extends StatelessWidget {
  const PickBox({
    required this.icon,
    required this.title,
    required this.value,
    required this.items,
    required this.onSelected,
    super.key,
  });

  final IconData icon;
  final String title;
  final String value;
  final List<(T, String)> items;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final c = PlantColours.of(context);
    return Material(
      color: c.soft,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: PopupMenuButton<T>(
        tooltip: '',
        position: PopupMenuPosition.under,
        onSelected: onSelected,
        itemBuilder: (_) => [
          for (final (value, words) in items)
            PopupMenuItem(value: value, child: Text(words)),
        ],
        child: Container(
          constraints: const BoxConstraints(minHeight: 52),
          padding: const EdgeInsets.fromLTRB(10, 6, 6, 6),
          child: Row(
            children: [
              Icon(icon, size: 20, color: c.leaf),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: text.bodySmall),
                    Text(
                      value,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodySmall!.copyWith(
                        color: c.text,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.arrow_drop_down, color: c.quietText),
            ],
          ),
        ),
      ),
    );
  }
}

/// One line of a list in a card, with a sign before it.
class ActionRow extends StatelessWidget {
  const ActionRow({
    required this.icon,
    required this.title,
    required this.onTap,
    this.about,
    this.isDanger = false,
    this.isOpening = true,
    super.key,
  });

  final IconData icon;
  final String title;
  final String? about;
  final VoidCallback? onTap;

  /// Takes something away for good.
  final bool isDanger;

  /// Whether another page follows.
  final bool isOpening;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final c = PlantColours.of(context);
    final front = isDanger ? c.problem : c.leaf;
    return MergeSemantics(
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            child: Row(
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: c.soft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Icon(icon, size: 20, color: front),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: isDanger
                            ? text.titleSmall!.copyWith(color: c.problem)
                            : text.titleSmall,
                      ),
                      if (about != null) Text(about!, style: text.bodySmall),
                    ],
                  ),
                ),
                if (isOpening && onTap != null)
                  Icon(Icons.chevron_right, color: c.quietText),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Lines that belong together, under a small title.
class ActionGroup extends StatelessWidget {
  const ActionGroup({required this.title, required this.rows, super.key});

  final String title;
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 4, 24, 6),
        child: Semantics(
          header: true,
          child: Text(
            title,
            style: Theme.of(context).textTheme.titleSmall!
                .copyWith(color: PlantColours.of(context).leaf),
          ),
        ),
      ),
      SoftCard(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          children: [
            for (final (index, row) in rows.indexed) ...[
              if (index > 0) const Divider(indent: 62),
              row,
            ],
          ],
        ),
      ),
    ],
  );
}

typedef Choice = ({
  String text,
  String? tooltip,
  IconData? icon,
  bool isChosen,
  VoidCallback onTap,
});

/// A few short answers of the same width, in one row.
class ChoiceRow extends StatelessWidget {
  const ChoiceRow(this.choices, {super.key});

  final List<Choice> choices;

  @override
  Widget build(BuildContext context) {
    // Large words need rows of their own.
    if (textScaleOf(context) > 1.2) {
      return Wrap(
        spacing: 8,
        children: [
          for (final one in choices)
            Pill(
              text: one.text,
              tooltip: one.tooltip,
              icon: one.icon,
              isChosen: one.isChosen,
              onTap: one.onTap,
            ),
        ],
      );
    }
    final c = PlantColours.of(context);
    final corners = BorderRadius.circular(14);
    return Row(
      children: [
        for (final (index, one) in choices.indexed) ...[
          if (index > 0) const SizedBox(width: 6),
          Expanded(
            child: Semantics(
              button: true,
              selected: one.isChosen,
              label: one.tooltip,
              excludeSemantics: one.tooltip != null,
              onTap: one.tooltip == null ? null : one.onTap,
              child: Material(
                color: one.isChosen ? c.leaf : c.soft,
                borderRadius: corners,
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: one.onTap,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 6,
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (one.icon != null)
                            Icon(
                              one.icon,
                              size: 20,
                              color: one.isChosen ? c.onLeaf : c.quietText,
                            ),
                          Text(
                            one.text,
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall!
                                .copyWith(
                                  color: one.isChosen ? c.onLeaf : c.text,
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// The dashed place where something new goes.
class NewCard extends StatelessWidget {
  const NewCard({required this.text, required this.onTap, super.key});

  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = PlantColours.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(Shapes.side, 0, Shapes.side, 16),
      child: CustomPaint(
        painter: _Dashes(c.quietText),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(Shapes.card),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.add, color: c.text),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Text(
                      text,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Dashes extends CustomPainter {
  const _Dashes(this.colour);

  final Color colour;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = colour
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    final edge = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          (Offset.zero & size).deflate(1),
          const Radius.circular(Shapes.card),
        ),
      );
    for (final part in edge.computeMetrics()) {
      for (var at = 0.0; at < part.length; at += 12) {
        canvas.drawPath(part.extractPath(at, at + 7), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_Dashes old) => old.colour != colour;
}

/// Says that a page is empty and what to do about it.
class EmptyPage extends StatelessWidget {
  const EmptyPage({
    required this.picture,
    required this.title,
    required this.text,
    this.action,
    super.key,
  });

  final String picture;
  final String title;
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(32),
      child: Column(
        children: [
          Picture(picture, size: 96),
          const SizedBox(height: 16),
          Text(
            title,
            style: Theme.of(context).textTheme.titleLarge,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(text, textAlign: TextAlign.center),
          if (action != null) ...[const SizedBox(height: 24), action!],
        ],
      ),
    ),
  );
}

class ProblemPage extends StatelessWidget {
  const ProblemPage({required this.error, this.onRetry, super.key});

  final Object error;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => EmptyPage(
    picture: 'seedling',
    title: 'Your plants could not be opened',
    text:
        'They are still on this phone, and nothing was changed.\n\n'
        'Details: $error',
    action: onRetry == null
        ? null
        : FilledButton(onPressed: onRetry, child: const Text('Try again')),
  );
}

/// How far the words are larger than usual.
double textScaleOf(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(16) / 16;

/// What a page of the bar leaves free at its end, so that nothing hides
/// behind the bar.
double roomBelow(BuildContext context) =>
    MediaQuery.paddingOf(context).bottom + 24;

void say(BuildContext context, String text, {VoidCallback? onUndo}) {
  final messenger = ScaffoldMessenger.of(context);
  messenger.clearSnackBars();
  messenger.showSnackBar(
    SnackBar(
      content: Text(text),
      persist: false,
      action: onUndo == null
          ? null
          : SnackBarAction(label: 'Undo', onPressed: onUndo),
    ),
  );
}

/// Runs a change, and says so if it fails.
Future<bool> tryTo(
  ScaffoldMessengerState messenger,
  Future<void> Function() change,
) async {
  try {
    await change();
    return true;
  } on Object catch (error) {
    messenger
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(content: Text('That could not be saved. Details: $error')),
      );
    return false;
  }
}
