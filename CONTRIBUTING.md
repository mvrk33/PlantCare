# Contributing

Open an issue before a large change, so that no work is wasted.

1. Fork, and make a branch.
2. Keep to the layers in [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md). A test checks them.
3. Run these before a pull request:

```
dart format lib test
dart analyze --fatal-infos lib test
flutter test
```

**Changing the tables?** Raise `schemaVersion`, add an upgrade step, then run `dart run build_runner build` and `dart run drift_dev schema dump lib/data/db/app_database.dart test/data/schemas/`. Never edit the layout of a published version. A backup says which layout it has, so `checkedTables` must then learn to read the older one as well.

**Changing the planner?** Plants come first: nothing before the earliest day, nothing after the latest. `test/domain` tries this with 10,000 random homes.

**Changing cloud sync?** Test the rules against a local Firestore emulator. From `firebase/`, run `firebase emulators:exec --only firestore --project demo-plantcare "python ../tool/cloud_rules_test.py"`. See [Android cloud setup](docs/RELEASE.md#android-cloud-setup) for configured builds.

**Plant facts** need a source that others can open. Do not copy sentences or whole tables. See [docs/PLANT_DATA.md](docs/PLANT_DATA.md).

**New words for plants?** Add them to `lib/domain/plant_voice.dart`. They ask and never blame, and the test there will tell you when they do not.

**New packages, data, pictures and models** need a licence that allows commercial use. Copyleft code (GPL, AGPL) cannot go into the app.

Contributions are published under the [MIT licence](LICENSE).
