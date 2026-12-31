# Product requirements: MVP

Version 1.0 for Android. iOS is skipped for now.

## Goal

A person with many plants adds them, gets a small number of care rounds, enters care in seconds, and never loses the data. All without the internet.

## In and out

| In | Out for now |
|---|---|
| Plants, photos, tags, spaces | Weather, identification, health helper |
| 50 reviewed species | Growth charts and journal page |
| Rules, planner, soil checks, seasons by month | Maps, 3D, AR, QR labels |
| Care round, calendar, history | Sync, accounts, household |
| One daily reminder | Home screen widget |
| Encrypted backup, plain export | Sensors, Google Play, F-Droid |
| English, prepared for other languages | Translations |

## Requirements

**Must** is needed for release. **Should** may move if it delays release.

### Plants
| ID | Requirement | |
|---|---|---|
| P1 | Add a plant with only a name. Everything else can wait | Must |
| P2 | Pick a species from an offline search by common or scientific name, or none | Must |
| P3 | Add photos from camera or gallery. Location data is removed | Must |
| P4 | Record space, pot, date acquired, height, growth stage, notes and tags | Must |
| P5 | The profile shows "Your plant" apart from "About this species", with sources | Must |
| P6 | Mark as dead or given away, and keep the history | Must |
| P7 | Add several similar plants at once | Should |
| P8 | Search and filter by space, tag, species and care state | Must |

### Spaces
| ID | Requirement | |
|---|---|---|
| S1 | Create, rename, order and delete spaces. Deleting asks where the plants go | Must |
| S2 | Set indoor, covered or outdoor, and light | Must |
| S3 | A space shows its plants, what is due and what comes next | Must |
| S4 | Move several plants at once | Should |

### Care
| ID | Requirement | |
|---|---|---|
| C1 | Rules by weekday, interval and soil check, with month factors and pauses | Must |
| C2 | The planner follows every limit in [SCHEDULING_ENGINE.md](SCHEDULING_ENGINE.md) | Must |
| C3 | Each item shows its reason, and until when it can wait | Must |
| C4 | A round lists plants by room in walking order | Must |
| C5 | Answers: Wet, Damp, Dry and watered, Watered, Postpone, Skip | Must |
| C6 | "All done except…" for a room or the round | Must |
| C7 | Enter care for an earlier day. Undo any entry | Must |
| C8 | Fertilising is shown inside a watering | Must |
| C9 | Setting: fewer days or closer to ideal, days that do not work, grouping off | Must |
| C10 | A calendar with past care, the plan for 8 days and an estimate after that | Must |
| C11 | Holiday mode | Should |

### Reminders
| ID | Requirement | |
|---|---|---|
| R1 | One a day at most, at a time the user picks, only when something needs care | Must |
| R2 | Never more than 30 planned ahead, renewed as described in [LOCAL_FIRST_ARCHITECTURE.md](LOCAL_FIRST_ARCHITECTURE.md) | Must |
| R3 | A test in Settings shows whether reminders arrive, with help for that phone | Must |
| R4 | The app is fully usable when reminders are refused | Must |

### Data
| ID | Requirement | |
|---|---|---|
| D1 | Everything works in flight mode, with no account | Must |
| D2 | Encrypted backup to a file, and restore that checks first | Must |
| D3 | Plain export with CSV and photos | Must |
| D4 | The internet is only used to look for updates, and only after a yes | Must |
| D5 | Delete all data, after offering a backup | Must |

## Quality

| Area | Requirement |
|---|---|
| Speed | Opens in under 2 seconds on a low-cost Android phone. Lists of 500 plants scroll smoothly |
| Systems | Android 7 or later, [as Flutter supports](https://docs.flutter.dev/reference/supported-platforms) |
| Accessibility | WCAG 2.2 AA contrast, 48 dp targets, screen reader, 200% text, never colour alone |
| Size | Download under 40 MB, with species data |
| Safety | No diagnosis, no dosing. Toxicity needs two sources, otherwise "Not known" |

## Main stories and acceptance

**First plant.** *Given* a fresh install in flight mode, *when* I enter "Tulsi" and pick the balcony, *then* it is saved in under a minute and I see when to check it first.

**A round.** *Given* 10 plants due in 3 rooms, *when* I finish all but one, *then* it takes at most 4 taps, and the last plant stays due with its reason.

**Soil is still wet.** *Given* a check today, *when* I tap Wet, *then* no watering is recorded, I see the next check day, and the rhythm becomes longer once the soil is dry.

**Watered earlier.** *Given* I watered on Sunday, *when* I enter it on Tuesday, *then* the plan counts from Sunday and says what changed.

**Impossible days.** *Given* I can only do Saturdays and own a fern, *then* the app names the fern and suggests a day. It does not hide the conflict.

**New phone.** *Given* a backup from the old phone, *when* I restore it with the password, *then* all plants, photos, history and learned rhythms are there.

**Wrong password.** *When* I restore with a wrong password, *then* nothing on the phone changes.

## Risks

| Risk | Chance | Effect | Answer |
|---|---|---|---|
| Species data takes much longer than code | High | High | 50 first, app is useful with none |
| Wrong care advice harms plants | Medium | High | Checks before water, short start values, review |
| Reminders do not arrive on some phones | High | Medium | Test page, "Today" is right without them |
| OpenPlants grows faster | Medium | Medium | Stay with planner and data safety. Consider working together |
| Three apps for one person | High | High | Small MVP, copy proven parts from Spendlight |

## Assumptions to check

- People will answer a soil question if it is one tap. Test with 5 people before building everything around it.
- Three steps between "fewer days" and "closer to ideal" are understood.
- Collectors enter existing plants when it takes under 20 seconds each.
