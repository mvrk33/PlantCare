# PlantCare

**Turns many plants into a few calm care rounds.** Free and open source. Works offline without an account.

> **Early development.** You can use it every day. Make a backup now and then, under Settings.

<img src="docs/images/today.png" width="240" alt="Today: 2 plants to look after, over a drawn garden, then the week and the plants of the balcony"> <img src="docs/images/new-plant.png" width="240" alt="Adding a plant: its space, and how dry the soil should get"> <img src="docs/images/dark.png" width="240" alt="The spaces in dark colours">

## The idea

Most plant apps remind you of each plant alone. With 25 plants, there is something to do almost every day, and fixed schedules water too much.

PlantCare

- **groups care into rounds**, room by room, and never outside the days that are fine for each plant,
- **asks about the soil** instead of telling you to water, and learns how fast each plant dries,
- **knows how a plant grows**: in a pot, hanging, in the ground or in a glass of water,
- **shows growth and seasons** with sourced flowering and fruiting months where available. Open a plant to record dated milestones, from new leaves to harvests. To correct or remove one, edit its line in Notes,
- **says why** a plant is planned for a day, and how long it can wait,
- **keeps your garden on your phone.** Start without an account, restore a backup file, or sign in with Google or email to keep your garden on several Android phones. You can also sign in later from Settings. [Privacy](PRIVACY.md)

In a simulated year with 25 plants, separate reminders needed 6.9 care days a week. The planner needed 2.8, with slightly less water. Real homes will differ. [How it works](docs/SCHEDULING_ENGINE.md)

## State

| Done | Next |
|---|---|
| Planner that learns from the soil | Holiday mode |
| Plants, spaces, photos, history | Several plants at once |
| Backup, export, updates in the app | |
| Guide with 181 plants and photos, names in ten Indian languages | |
| Reminders written by your plants, and a calendar | |

Android only for now. The whole plan is in [docs](docs/README.md).

## Install it

Download the newest APK from [Releases](https://github.com/mvrk33/PlantCare/releases) and open it on your phone. Most phones need the file with `arm64` in its name. Android 7 or later. From version 0.3.0 on, PlantCare can update itself, if you allow it.

## Build it

You need [Flutter](https://docs.flutter.dev/get-started/install) 3.50.4 and the Android SDK.

```
flutter pub get
flutter test
flutter run
```

## Help

Problems, ideas and plant facts with a source are welcome as [issues](https://github.com/mvrk33/PlantCare/issues). For code, see [CONTRIBUTING.md](CONTRIBUTING.md).

[MIT](LICENSE). Pictures and font are [by others](THIRD_PARTY.md).
