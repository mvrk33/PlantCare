# Architecture

## Starting point

Before this plan, the repository held one commit with an MIT licence and nothing else.

| Question | Answer |
|---|---|
| What works, what can be reused here? | Nothing yet |
| What needs restructuring? | Nothing |
| Decisions to keep | MIT licence |
| Limits | One developer, Windows, no Mac, two other apps to maintain |

What can be reused comes from **Spendlight**, which belongs to the same author and is also MIT:

| Part | Use |
|---|---|
| Layers with a test that enforces them | Copy the idea and the test |
| Drift set-up, saved layouts, upgrade tests | Copy |
| Sealed backup (`sealed_box.dart`, `snapshot.dart`) | Adapt, and add photos |
| Reminder scheduling | Adapt |
| CI with pinned actions | Copy |
| Dates as calendar days | Copy |
| Encrypted live database, app lock, Firebase backup | Leave out |

PlantCare uses [Event Counter](https://github.com/mvrk33/EventCounter) as the reference for the account, restore, sign-out and deletion flows. The garden lives in Drift. Sync combines records from each phone, including distinct care events.

Code is copied and then owned by PlantCare. A shared package can follow when the same code has stayed equal in two apps for some months.

## Layers

| Folder | Holds | May import |
|---|---|---|
| `lib/domain` | Planner, windows, learning, calendar days. Plain Dart | Nothing |
| `lib/data` | Database, photos, backup, cloud sync, reminders, species file | `domain` |
| `lib/state` | Providers that join data and screens | `domain`, `data` |
| `lib/ui` | Theme and shared components | `domain` |
| `lib/features` | One folder per screen or flow. They never import each other | `domain`, `state`, `ui` |
| `lib/app` | Start, routes, wiring | Everything |

```mermaid
flowchart TD
    app --> features
    features --> state & ui
    state --> data --> domain
    state --> domain
    ui --> domain
    subgraph data
      db[(user.sqlite)]
      species[(species.sqlite)]
      photos[photo files]
      reminders
      backup
    end
```

A test reads all imports and fails if a layer is crossed.

## Main flow

```mermaid
sequenceDiagram
    actor U as User
    participant R as Round screen
    participant S as Care store
    participant P as Planner
    participant N as Reminders
    U->>R: Taps "Wet"
    R->>S: Add care event
    S-->>P: Changed history
    P-->>R: New plan with reasons
    P-->>N: Replace planned reminders
    R-->>U: "Check again on Saturday" and Undo
```

One change goes one way: event, plan, screen and reminders. The plan is never saved, so nothing can go out of step.

## Ports for later

Only these places get an interface, because a second version is really expected:

| Interface | First version | Later |
|---|---|---|
| `Clock` | Phone | Test |
| `SpeciesSource` | Bundled file | Added downloads |
| `WeatherSource` | None | Open-Meteo, MET Norway |
| `PlantIdentifier` | None | Pl@ntNet, on the phone |
| `BackupTarget` | File | WebDAV, Drive |

They are added when first needed, not before. Everything else is a plain class.

## Network

The network code lives under `lib/data/updates` and `lib/data/cloud`. Updates and garden sync are optional. The planner and reminders read the local database and run offline.

On Android, Firebase Authentication identifies an account, and Firestore rules limit access to that account's garden. Sync uploads individual records, keeps deletion records for devices that were offline, and uses a garden revision to avoid rereading collections when nothing has changed. The device keeps its sync state outside file backups.

## Photos

Import, turn upright, remove metadata, shrink, save, then write the row. If the app stops halfway, a file without a row remains and is cleaned up later. The other order could leave a row without a picture. Work runs in an isolate, so that the screen never stops.

## Errors

- Expected problems (wrong password, no space left, permission refused) are return values that a screen must handle.
- Unexpected ones are written to a local log. The user can read it and share it. Nothing is sent by itself.
- A database that cannot be opened leads to a recovery page. It is never replaced.

## Security and privacy

| Danger | Protection |
|---|---|
| Others see photos of the home | App sandbox, metadata removed, optional cloud sync with account-scoped access |
| Backup file is stolen | Password, Argon2id, XChaCha20-Poly1305 |
| Damaged or hostile backup file | Size limits, checks before writing, no paths taken from the file |
| Package with bad code | Few packages, lock file, OSV-Scanner |
| Service key is taken from the app | There is none |

## Testing

| Kind | For |
|---|---|
| Unit | Domain, close to complete coverage |
| Random input | Planner limits, backup and restore |
| Upgrade | Every published database version |
| Widget and picture comparison | Components in light, dark, 200% text |
| Integration | The flows in [PRD.md](PRD.md), on Android |
| By hand | Reminders on real phones, screen reader |

Test jobs that do not depend on each other run in parallel in CI.

## Decisions

| # | Decision | Would change if |
|---|---|---|
| 1 | Flutter | AR became the main feature |
| 2 | No server | Households become a proven need |
| 3 | Plan is calculated, not stored | Planning took longer than 50 ms on phones |
| 4 | Live database not encrypted, backups encrypted | Users ask for an app lock |
| 5 | Own species file | A good open database appears |
| 6 | Package name `io.github.mvrk33.plantcare`, like Spendlight | Decided. **It cannot change after release** |
