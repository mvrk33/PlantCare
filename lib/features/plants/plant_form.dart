import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/calendar_day.dart';
import '../../domain/care_rule.dart';
import '../../domain/garden.dart';
import '../../domain/species.dart';
import '../../state/providers.dart';
import '../../state/species.dart';
import '../../ui/language_menu.dart';
import '../../ui/parts.dart';
import '../../ui/pictures.dart';
import '../../ui/space_dialog.dart';
import '../../ui/theme.dart';
import '../../ui/words.dart';
import 'pick_photo.dart';

enum _Mode { check, interval, weekdays }

/// Adds a plant, or changes the one with [id].
class PlantForm extends ConsumerStatefulWidget {
  const PlantForm({this.id, this.speciesId, super.key});

  final String? id;

  /// From the guide, to begin with what is known about it.
  final String? speciesId;

  @override
  ConsumerState<PlantForm> createState() => _PlantFormState();
}

class _PlantFormState extends ConsumerState<PlantForm> {
  final _name = TextEditingController();
  final _scientific = TextEditingController();
  final _notes = TextEditingController();
  final _days = TextEditingController(text: '5');
  final _weeks = TextEditingController(text: '6');
  final _waterDays = TextEditingController(text: '7');
  final _nameFocus = FocusNode();

  String? _spaceId;
  var _growsIn = GrowsIn.pot;
  var _mode = _Mode.check;
  var _dryness = Dryness.surface;
  var _weekdays = <int>{};
  var _isFed = false;
  CalendarDay? _acquiredOn;
  CalendarDay? _lastWatered;
  String? _photo;

  Plant? _before;
  var _isReady = false;
  var _isTaken = false;

  /// Whether the watering of a known plant is being changed by hand.
  var _isOwnWatering = false;
  var _isMoreOpen = false;
  var _isSaving = false;
  String? _problem;

  @override
  void initState() {
    super.initState();
    if (widget.id == null) _isReady = true;
  }

  @override
  void dispose() {
    for (final field in [
      _name,
      _scientific,
      _notes,
      _days,
      _weeks,
      _waterDays,
    ]) {
      field.dispose();
    }
    _nameFocus.dispose();
    super.dispose();
  }

  void _fill(Plant plant) {
    _before = plant;
    _isReady = true;
    _isOwnWatering = true;
    _isMoreOpen = true;
    _name.text = plant.name;
    _scientific.text = plant.scientificName ?? '';
    _notes.text = plant.notes;
    _spaceId = plant.spaceId;
    _acquiredOn = plant.acquiredOn;
    _growsIn = plant.growsIn;
    switch (plant.rules[CareKind.water]?.rule) {
      case CheckRule(:final dryness):
        _mode = _Mode.check;
        _dryness = dryness;
      case IntervalRule(:final ideal) when _growsIn == GrowsIn.water:
        _waterDays.text = '$ideal';
      case IntervalRule(:final ideal):
        _mode = _Mode.interval;
        _days.text = '$ideal';
      case WeekdayRule(:final weekdays):
        _mode = _Mode.weekdays;
        _weekdays = {...weekdays};
      case null:
        break;
    }
    if (plant.rules[CareKind.feed]?.rule case IntervalRule(:final ideal)) {
      _isFed = true;
      _weeks.text = '${(ideal / 7).round()}';
    }
  }

  /// A day of play for each five, so that plants can share a round.
  static IntervalRule _interval(int days) =>
      IntervalRule((days * 0.8).ceil(), days, (days * 1.2).floor());

  /// Null, with a reason in [_problem], if something is missing.
  Map<CareKind, CareRule>? _rules() {
    final isInWater = _growsIn == GrowsIn.water;
    final days = int.tryParse(isInWater ? _waterDays.text : _days.text) ?? 0;
    final weeks = int.tryParse(_weeks.text) ?? 0;
    if ((isInWater || _mode == _Mode.interval) && (days < 1 || days > 365)) {
      _problem = 'Enter a number of days from 1 to 365.';
      return null;
    }
    if (!isInWater && _mode == _Mode.weekdays && _weekdays.isEmpty) {
      _problem = 'Choose at least one day of the week.';
      return null;
    }
    if (_isFed && (weeks < 1 || weeks > 52)) {
      _problem = 'Enter a number of weeks from 1 to 52.';
      return null;
    }
    return {
      CareKind.water: switch (_mode) {
        _ when isInWater => _interval(days),
        _Mode.check => _growsIn.firstRule(_dryness),
        _Mode.interval => _interval(days),
        _Mode.weekdays => WeekdayRule(_weekdays),
      },
      if (_isFed) CareKind.feed: _interval(weeks * 7),
    };
  }

  Future<void> _save({bool andAnother = false}) async {
    if (_isSaving) return;
    setState(() => _problem = null);
    if (_name.text.trim().isEmpty) {
      setState(() => _problem = 'Give your plant a name.');
      _nameFocus.requestFocus();
      return;
    }
    final rules = _rules();
    if (rules == null) {
      setState(() {});
      return;
    }
    setState(() => _isSaving = true);
    final store = ref.read(storeProvider);
    final files = ref.read(photoFilesProvider);
    final today = ref.read(todayProvider);
    final messenger = ScaffoldMessenger.of(context);
    final id = _before?.id ?? PlantStore.newId();
    final name = _name.text.trim();
    final isSaved = await tryTo(
      messenger,
      () => store.savePlant(
        id: id,
        name: name,
        rules: rules,
        today: today,
        spaceId: _spaceId,
        scientificName: _scientific.text,
        acquiredOn: _acquiredOn,
        notes: _notes.text,
        growsIn: _growsIn,
        lastWatered: _before == null ? _lastWatered : null,
      ),
    );
    // The plant is safe already, whatever happens to its picture.
    var isPhotoLost = false;
    if (isSaved && _photo != null) {
      try {
        await store.addPhoto(id, await files.import(_photo!, today));
      } on Object {
        isPhotoLost = true;
      }
    }
    if (!mounted) return;
    setState(() => _isSaving = false);
    if (!isSaved) return;
    say(
      context,
      isPhotoLost
          ? '$name is saved, but its photo could not be read'
          : '$name is saved',
    );
    if (!andAnother) return context.pop();
    setState(() {
      _name.clear();
      _scientific.clear();
      _notes.clear();
      _photo = null;
      _isOwnWatering = false;
    });
    _nameFocus.requestFocus();
  }

  Future<CalendarDay?> _pickDay(String question, CalendarDay? day) async {
    final today = ref.read(todayProvider);
    final now = DateTime(today.year, today.month, today.dayOfMonth);
    final picked = await showDatePicker(
      context: context,
      helpText: question,
      initialDate: day == null
          ? now
          : DateTime(day.year, day.month, day.dayOfMonth),
      firstDate: DateTime(1950),
      lastDate: now,
    );
    return picked == null ? null : CalendarDay.of(picked);
  }

  Future<void> _addSpace() async {
    final store = ref.read(storeProvider);
    final messenger = ScaffoldMessenger.of(context);
    final space = await askForSpace(context);
    if (space == null) return;
    String? id;
    await tryTo(messenger, () async {
      id = await store.addSpace(space.name, space.kind);
    });
    if (id != null && mounted) setState(() => _spaceId = id);
  }

  @override
  Widget build(BuildContext context) {
    final garden = ref.watch(gardenProvider).value;
    const empty = Scaffold(
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: TopRow(isForm: true),
        ),
      ),
    );
    if (garden == null) return empty;
    if (!_isReady) {
      final plant = garden.plant(widget.id!);
      if (plant == null) return empty;
      _fill(plant);
    }
    final library = ref.watch(speciesProvider).value;
    ref.watch(nameLanguageProvider);
    if (!_isTaken && library != null && widget.speciesId != null) {
      _isTaken = true;
      if (library.byId(widget.speciesId) case final one?) {
        _take(one, withName: true);
      }
    }
    final known = library?.of(
      Plant(id: '', name: '', scientificName: _scientific.text),
    );
    final isTyping = MediaQuery.viewInsetsOf(context).bottom > 0;
    final today = ref.watch(todayProvider);
    final isNew = _before == null;
    final c = PlantColours.of(context);
    const gap = SizedBox(height: 16);
    Widget pills(List<Widget> children) =>
        Wrap(spacing: 8, runSpacing: 0, children: children);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 16),
          children: [
            TopRow(isForm: true, title: isNew ? 'New plant' : 'Change plant'),
            SoftCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      ValueListenableBuilder(
                        valueListenable: _name,
                        builder: (_, name, _) => _FormPicture(
                          name: name.text.trim(),
                          scientificName: _scientific.text,
                          growsIn: _growsIn,
                          photo: _photo,
                          example: known?.photo?.asset,
                          onPhoto: isNew
                              ? () async {
                                  final path = await pickPhoto(context);
                                  if (path != null && mounted) {
                                    setState(() => _photo = path);
                                  }
                                }
                              : null,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: _name,
                          focusNode: _nameFocus,
                          autofocus: isNew && widget.speciesId == null,
                          textCapitalization: TextCapitalization.sentences,
                          decoration: const InputDecoration(
                            labelText: 'Name',
                            hintText: 'Tulsi',
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (library != null)
                    ListenableBuilder(
                      listenable: Listenable.merge([_name, _scientific]),
                      builder: (_, _) => _Suggestions(
                        library: library,
                        name: _name.text,
                        scientificName: _scientific.text,
                        onOther: () => setState(_scientific.clear),
                        onTaken: (one) => setState(
                          () => _take(
                            one,
                            // More words than its name are the user's own.
                            withName: !_name.text.trim().contains(' '),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (_growsIn == GrowsIn.water)
              TitledCard(
                title: 'Fresh water',
                children: [
                  _NumberField(controller: _waterDays, label: 'Days between'),
                ],
              )
            else if (known != null && !_isOwnWatering)
              _advice(known)
            else
              TitledCard(
                title: 'When to water',
                children: [
                  pills([
                    for (final (mode, words) in const [
                      (_Mode.check, 'When the soil is dry'),
                      (_Mode.interval, 'Every few days'),
                      (_Mode.weekdays, 'Fixed weekdays'),
                    ])
                      Pill(
                        text: words,
                        isChosen: _mode == mode,
                        onTap: () => setState(() => _mode = mode),
                      ),
                  ]),
                  const SizedBox(height: 12),
                  switch (_mode) {
                    _Mode.check => _drynessChoice(),
                    _Mode.interval => _NumberField(
                      controller: _days,
                      label: 'Days between',
                    ),
                    _Mode.weekdays => pills([
                      for (var day = 1; day <= 7; day++)
                        Pill(
                          text: shortWeekday(day),
                          tooltip: weekdayName(day),
                          isChosen: _weekdays.contains(day),
                          onTap: () => setState(
                            () => _weekdays.contains(day)
                                ? _weekdays.remove(day)
                                : _weekdays.add(day),
                          ),
                        ),
                    ]),
                  },
                ],
              ),
            TitledCard(
              title: 'Space',
              children: [
                pills([
                  for (final space in garden.spaces)
                    Pill(
                      text: space.name,
                      isChosen: _spaceId == space.id,
                      onTap: () => setState(
                        () => _spaceId = _spaceId == space.id ? null : space.id,
                      ),
                    ),
                  Pill(
                    text: 'New space',
                    icon: Icons.add,
                    isChosen: false,
                    onTap: _addSpace,
                  ),
                ]),
                const SizedBox(height: 10),
                Semantics(
                  header: true,
                  child: Text(
                    'It grows',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                const SizedBox(height: 4),
                pills([
                  for (final growsIn in GrowsIn.values)
                    Pill(
                      text: growsIn.formTitle,
                      isChosen: _growsIn == growsIn,
                      onTap: () => setState(() => _growsIn = growsIn),
                    ),
                ]),
                if (_growsIn != GrowsIn.pot) ...[
                  const SizedBox(height: 6),
                  Text(
                    _growsIn.about,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ],
            ),
            if (isNew)
              TitledCard(
                title: 'Last watered',
                children: [
                  pills([
                    for (final (words, day) in [
                      ('Not sure', null),
                      ('Today', today),
                      ('Yesterday', today + -1),
                    ])
                      Pill(
                        text: words,
                        isChosen: _lastWatered == day,
                        onTap: () => setState(() => _lastWatered = day),
                      ),
                    Pill(
                      text: _isEarlier(today)
                          ? dayWords(_lastWatered!, today)
                          : 'Earlier',
                      isChosen: _isEarlier(today),
                      onTap: () async {
                        final day = await _pickDay(
                          'When was it watered?',
                          _lastWatered,
                        );
                        if (day != null && mounted) {
                          setState(() => _lastWatered = day);
                        }
                      },
                    ),
                  ]),
                ],
              ),
            if (!_isMoreOpen)
              SoftCard(
                onTap: () => setState(() => _isMoreOpen = true),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'More',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          Text(
                            'Fertiliser, notes, since when you have it',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.expand_more, color: c.quietText),
                  ],
                ),
              )
            else ...[
              SoftCard(
                child: Column(
                  children: [
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        'Fertiliser',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      subtitle: const Text(
                        'Joins a watering. Follow the label.',
                      ),
                      value: _isFed,
                      onChanged: (isOn) => setState(() => _isFed = isOn),
                    ),
                    if (_isFed)
                      _NumberField(controller: _weeks, label: 'Weeks between'),
                  ],
                ),
              ),
              TitledCard(
                title: 'More',
                children: [
                  TextField(
                    controller: _scientific,
                    autocorrect: false,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'Scientific name',
                      hintText: 'Ocimum tenuiflorum',
                    ),
                  ),
                  gap,
                  TextField(
                    controller: _notes,
                    maxLines: null,
                    minLines: 3,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(labelText: 'Notes'),
                  ),
                  gap,
                  pills([
                    Pill(
                      text: _acquiredOn == null
                          ? 'With you since …'
                          : 'With you since '
                                '${dayInside(_acquiredOn!, today)}',
                      icon: Icons.calendar_today_outlined,
                      isChosen: _acquiredOn != null,
                      onTap: () async {
                        final day = await _pickDay(
                          'Since when do you have it?',
                          _acquiredOn,
                        );
                        if (day != null && mounted) {
                          setState(() => _acquiredOn = day);
                        }
                      },
                    ),
                    if (_acquiredOn != null)
                      TextButton(
                        onPressed: () => setState(() => _acquiredOn = null),
                        child: const Text('Clear'),
                      ),
                  ]),
                ],
              ),
            ],
          ],
        ),
      ),
      bottomNavigationBar: Material(
        color: c.page,
        child: SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              16,
              8,
              16,
              8 + MediaQuery.viewInsetsOf(context).bottom,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_problem != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        _problem!,
                        style: TextStyle(color: c.problem),
                      ),
                    ),
                  ),
                FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                  ),
                  onPressed: _isSaving ? null : _save,
                  child: const Text('Save'),
                ),
                if (isNew && !isTyping)
                  TextButton(
                    onPressed: _isSaving ? null : () => _save(andAnother: true),
                    child: const Text('Save and add another'),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Takes over what is known. Everything can still be changed.
  void _take(Species one, {required bool withName}) {
    final language = ref.read(nameLanguageProvider).value;
    if (withName) {
      _name.text =
          one.nameIn(language)?.latin ?? one.nameLike(_name.text) ?? one.name;
      _name.selection = TextSelection.collapsed(offset: _name.text.length);
    }
    _scientific.text = one.scientificName;
    _dryness = one.dryness;
    _mode = _Mode.check;
    if (!one.growsIn.contains(_growsIn)) _growsIn = one.growsIn.first;
    // In case somebody rather wants fixed days.
    _days.text = '${_growsIn.firstRule(one.dryness).startDays.round()}';
    _isOwnWatering = false;
    FocusManager.instance.primaryFocus?.unfocus();
    if (one.feedEveryWeeks case final weeks?) _weeks.text = '$weeks';
  }

  /// What is best for a known plant, without a question.
  Widget _advice(Species one) {
    final text = Theme.of(context).textTheme;
    final days = _growsIn.firstRule(_dryness).startDays.round();
    return TitledCard(
      title: 'Watering',
      trailing: TextButton(
        onPressed: () => setState(() => _isOwnWatering = true),
        child: const Text('Change'),
      ),
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.water_drop, color: PlantColours.of(context).water),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'About every ${days == 1 ? 'day' : '$days days'}',
                    style: text.titleSmall,
                  ),
                  Text('${_dryness.advice}.'),
                  const SizedBox(height: 4),
                  Text(
                    'A first guess for ${one.name}. PlantCare reminds you to '
                    'look, and learns from your answers.',
                    style: text.bodySmall,
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  bool _isEarlier(CalendarDay today) =>
      _lastWatered != null && _lastWatered! < today + -1;

  Widget _drynessChoice() {
    final c = PlantColours.of(context);
    final text = Theme.of(context).textTheme;
    return Column(
      children: [
        for (final dryness in Dryness.values)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Semantics(
              button: true,
              selected: dryness == _dryness,
              child: Material(
                color: dryness == _dryness ? c.chosen : c.soft,
                borderRadius: BorderRadius.circular(Shapes.button),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => setState(() => _dryness = dryness),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(dryness.title, style: text.titleSmall),
                              if (dryness == _dryness)
                                Text(dryness.example, style: text.bodySmall),
                            ],
                          ),
                        ),
                        if (dryness == _dryness)
                          Icon(Icons.check_circle, color: c.leaf),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Kinds of plants that fit the name, until one is chosen.
class _Suggestions extends ConsumerWidget {
  const _Suggestions({
    required this.library,
    required this.name,
    required this.scientificName,
    required this.onTaken,
    required this.onOther,
  });

  final SpeciesLibrary library;
  final String name;
  final String scientificName;
  final ValueChanged<Species> onTaken;
  final VoidCallback onOther;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final c = PlantColours.of(context);
    final language = ref.watch(nameLanguageProvider).value;
    final chosen = library.of(
      Plant(id: '', name: '', scientificName: scientificName),
    );
    if (chosen != null) {
      return Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Row(
          children: [
            Icon(Icons.check_circle, color: c.leaf, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '${chosen.name}. Its care is filled in.',
                style: text.bodySmall,
              ),
            ),
            TextButton(onPressed: onOther, child: const Text('Other')),
          ],
        ),
      );
    }
    final asked = name.trim();
    if (asked.length < 2 || scientificName.trim().isNotEmpty) {
      return const SizedBox();
    }
    var found = library.search(asked);
    // "Tulsi by the window": then the first word may tell.
    if (found.isEmpty && asked.contains(' ')) {
      final first = asked.split(' ').first;
      if (first.length > 2) found = library.search(first);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final one in found.take(4))
          InkWell(
            borderRadius: BorderRadius.circular(Shapes.button),
            onTap: () => onTaken(one),
            child: Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Row(
                children: [
                  PlantPicture(
                    name: one.name,
                    picture: one.picture,
                    example: one.photo?.asset,
                    size: 44,
                    radius: 14,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(one.name, style: text.titleSmall),
                        Text(
                          [
                            ?one.nameIn(language)?.script,
                            one.scientificName,
                          ].join(' · '),
                          style: text.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        if (found.isNotEmpty) ...[
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerLeft,
            child: LanguageMenu(
              language: language,
              onChosen: ref.read(nameLanguageProvider.notifier).choose,
            ),
          ),
        ],
      ],
    );
  }
}

/// How the plant will look in the app, and where its photo goes.
class _FormPicture extends StatelessWidget {
  const _FormPicture({
    required this.name,
    required this.scientificName,
    required this.growsIn,
    required this.photo,
    required this.example,
    required this.onPhoto,
  });

  final String name;
  final String scientificName;
  final GrowsIn growsIn;
  final String? photo;
  final String? example;
  final VoidCallback? onPhoto;

  @override
  Widget build(BuildContext context) {
    final c = PlantColours.of(context);
    final picture = PlantPicture(
      name: name,
      picture: Pictures.forPlant(name, scientificName, growsIn),
      photo: photo,
      example: example,
      size: 68,
    );
    if (onPhoto == null) return picture;
    return Semantics(
      button: true,
      label: photo == null ? 'Photo' : 'Other photo',
      child: InkWell(
        borderRadius: BorderRadius.circular(Shapes.button),
        onTap: onPhoto,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            picture,
            Positioned(
              right: -4,
              bottom: -4,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: c.leaf,
                  shape: BoxShape.circle,
                  border: Border.all(color: c.card, width: 2),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(5),
                  child: Icon(
                    Icons.add_a_photo_outlined,
                    size: 14,
                    color: c.onLeaf,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NumberField extends StatelessWidget {
  const _NumberField({required this.controller, required this.label});

  final TextEditingController controller;
  final String label;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: TextField(
      controller: controller,
      keyboardType: TextInputType.number,
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(3),
      ],
      decoration: InputDecoration(labelText: label),
    ),
  );
}
