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

**Changing the planner?** Plants come first: nothing before the earliest day, nothing after the latest. `test/domain` tries this with 10,000 random homes.

**Plant facts** need a source that others can open. Do not copy sentences or whole tables. See [docs/PLANT_DATA.md](docs/PLANT_DATA.md).

**New packages, data, pictures and models** need a licence that allows commercial use. Copyleft code (GPL, AGPL) cannot go into the app.

Contributions are published under the [MIT licence](LICENSE).
