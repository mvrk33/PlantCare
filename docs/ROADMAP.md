# Roadmap

Phases end when their acceptance criteria are met, not on a date. Each step is usable and can be released.

## Versions

| Version | Contents | Ready when |
|---|---|---|
| 0.1.0 | Planner and groundwork | Released |
| 0.2.0 | Plants, spaces, photos, Today, how a plant grows | Released |
| **0.3.0** | Encrypted backup and restore, export, erase, updates in the app | Released |
| **0.4.0** | One daily reminder, a test whether reminders arrive, calendar | Released. Still to show: that they arrive for 7 days on 3 phone brands |
| **0.5.0** | Guide with 181 plants and photos, names in ten languages, offline search | Every fact has a source. Still open: a person who knows plants checks them |
| **0.6.0** | Which water suits which plant, sorted on Today | Each statement has a source |
| **0.7.0** | Optional Google or email sign-in, garden restore and sync on Android | The garden and care planner work offline without signing in |
| 0.7.1 | First-launch setup, shared account and cloud restore flow, and backup file preview | Check sign-in, restore and edits made offline on two Android phones |
| 0.8.0 | Holiday mode, several plants at once, accessibility | 6 weeks of use with at least 15 real plants |
| 1.0.0 | What the trial at home and other users showed | No lost data |
| 1.1 | Growth charts, journal, home screen widget, QR labels | |
| 1.2 | Weather and monsoon mode, automatic backup to WebDAV | |
| 1.3 | 150 or more profiles, local names, warnings for pets and children | |
| 1.4 | Identification, helper for sick plants | |
| 2.0 | 2D map | |

## Phase 1: research and foundation

**State:** done on 31 December 2026.

| | |
|---|---|
| Features | These documents, then an empty app with CI |
| Complexity | Low |
| Risks | Planning too long |
| Deliverables | Flutter project, layers with test, theme, CI for Android |
| Accepted when | A fresh clone builds and passes all checks |
| Tests | CI itself |

## Phase 2: standalone MVP

Built in slices, each complete from database to screen:

| Slice | Contents | Complexity | Accepted when |
|---|---|---|---|
| 2.1 Engine, **done** | Windows, planner, learning. No screens | High | All tests in [SCHEDULING_ENGINE.md](SCHEDULING_ENGINE.md) that need no phone pass |
| 2.2 Plants and spaces, **done** | Database, photos, lists, profile | Medium | 50 plants can be entered and found, offline |
| 2.3 Today and round, **done** | Rules, answers, undo, reasons | High | The round stories in [PRD.md](PRD.md) pass |
| 2.4 **Own use begins** | | | You use it at home with at least 15 plants |
| 2.5 Safety, **done** | Backup, restore, export, erase, updates in the app | Medium | Restore works on another phone. An update keeps all plants |
| 2.6 Reminders and calendar, **built** | | Medium | Arrive for 7 days on 3 phone brands, one of them known to stop apps |
| 2.7 Species | 50 reviewed profiles, sources page | Medium, slow | Each has two sources and a second reader |
| 2.8 Polish and release | Accessibility, texts, privacy page | Medium | 12 testers for 14 days, no data loss |

| | |
|---|---|
| Depends on | Phase 1. Java and Android tools on this computer |
| Risks | Species writing drags on, reminders on some phones |
| Deliverables | GitHub releases, with updates in the app |
| Tests | Unit, random input, upgrade, widget, integration, 6 weeks at home |

The engine comes first because it is the main difference and the largest uncertainty. Backup comes before other people get the app.

## Phase 3: intelligent plant care

| Step | Complexity | Needs |
|---|---|---|
| Growth charts, photo comparison, journal | Medium | MVP |
| Holiday mode, plant sitter sheet, widget, QR labels | Low to medium | MVP |
| Weather and monsoon mode | Medium | Reply from Open-Meteo |
| Seasons and dormancy per species, 150 or more profiles | High, slow | Reviewers |
| Symptom helper | High | Reviewed content |
| Pl@ntNet with own key | Medium | Test with 50 photos |
| Identification on the phone | Medium | Test of Iris |
| Automatic backup to WebDAV | Medium | |
| Local names, first translations | Medium | Native speakers |

| | |
|---|---|
| Risks | Weather limits, wrong advice, effort for content |
| Accepted when | Each online feature can be off without any loss elsewhere. The symptom helper was judged useful for 30 known cases |
| Tests | Old forecasts, no network, refused location, wrong key |

## iOS release

**Skipped for now.** Could start when Android is stable. Needs access to an iPhone and a successful Apple enrolment. See [IOS_DEVELOPMENT.md](IOS_DEVELOPMENT.md).

## Phase 4: spatial experience

| Step | Complexity | Start only if |
|---|---|---|
| 1. 2D map | Medium | MVP users ask for it, or a drawing test shows it helps |
| 2. 3D view | Very high | The 2D map is used, and the test runs at 30 frames a second |
| 3. Camera suggestions | High | The 8-week photo test succeeds |
| 4. Temporary AR labels | Very high | Steps 3 and the room test succeed |

| | |
|---|---|
| Risks | Much work for little use, iOS cannot be debugged without a Mac |
| Deliverables | Each step alone, or a short note why it was stopped |
| Accepted when | Finding a plant is faster than in the list |
| Tests | Low-cost phones, battery for 10 minutes, screen reader alternative |

## Phase 5: automation

Sensors (Bluetooth or Home Assistant, local only), household sharing, voice, questions in plain language.

| | |
|---|---|
| Complexity | Very high |
| Depends on | Real requests, and test devices |
| Risks | Many devices, and a server with other people's data |
| Accepted when | A sensor reading is only ever "observed". Nothing waters by itself |
| Tests | Lost connection, wrong readings, two phones changing the same plant |

## Phase 6: family of apps

Shared look first. Then calendar files and the share menu, without any app needing another. A shared account only if at least two apps run a server anyway.

| | |
|---|---|
| Complexity | Low for sharing, high for an account |
| Risks | Changes in one app break the others |
| Accepted when | Each app works the same with the others removed |

## Small tests to run early

| Test | Why now |
|---|---|
| Photos of 20 plants, 5 each | The repeat is due after 4 and 8 weeks |
| Five people with clickable drawings | Cheapest moment to change navigation |
| Message to Open-Meteo and OpenPlantbook | Replies take time |
| Search for a plant-wise reviewer | Longest task of the MVP |

## Stop rules

- If own use in 2.4 does not reduce care days, change the engine before going on.
- If the MVP grows, "should" items move out first.
- If a phase 4 test fails, the idea is closed with a note and not tried again without new facts.
