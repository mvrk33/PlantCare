# PlantCare

**Turns many plants into a few calm care rounds.** Free, open source, offline, no account.

> **Early development.** The planner works and is tested. The screens for adding plants come next, so there is no app to install yet.

## The idea

Most plant apps remind you of each plant alone. With 25 plants, there is something to do almost every day, and fixed schedules water too much.

PlantCare

- **groups care into rounds**, room by room, and never outside the days that are fine for each plant,
- **asks about the soil** instead of telling you to water, and learns how fast each plant dries,
- **says why** a plant is planned for a day, and how long it can wait,
- **keeps everything on your phone.** The app does not even ask for internet access.

In a simulated year with 25 plants, separate reminders needed 6.9 care days a week. The planner needed 2.8, with slightly less water. Real homes will differ. [How it works](docs/SCHEDULING_ENGINE.md)

## State

| Done | Next |
|---|---|
| Research and plan | Plants, spaces and photos |
| Planner, soil learning, history rules | Today and the care round |
| Checks for every change | Backup, reminders, calendar, plant profiles |

Android only for now. The whole plan is in [docs](docs/README.md).

## Build it

You need [Flutter](https://docs.flutter.dev/get-started/install) 3.50.4 and the Android SDK.

```
flutter pub get
flutter test
flutter run
```

## Help

Problems, ideas and plant facts with a source are welcome as [issues](https://github.com/mvrk33/PlantCare/issues). For code, see [CONTRIBUTING.md](CONTRIBUTING.md).

[MIT](LICENSE)
