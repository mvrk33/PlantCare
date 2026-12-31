# Local-first architecture

The phone holds the data. Everything needed to look after plants works in flight mode, without an account, for as long as the app is installed.

## Rules

1. Screens read only from the local database. No screen waits for the network.
2. A network feature adds information. It never blocks, replaces or hides local data.
3. Nothing leaves the phone before the user has turned that feature on, and the switch says what is sent and to whom.
4. A failed migration never deletes or replaces a database.
5. Any export can be read without PlantCare.

```mermaid
flowchart LR
    UI[Screens] --> ST[Riverpod providers]
    ST --> DB[(Local SQLite)]
    ST --> FS[Photo files]
    SP[(Bundled species data<br/>read-only)] --> ST
    DB --> EN[Scheduling engine] --> ST
    EN --> NO[Local reminders]
    DB <--> BK[Encrypted backup file]
    BK -. chosen by the user .-> DR[Files, WebDAV or Drive]
    WE[Weather] -. opt-in .-> CA[(Local cache)] --> EN
    AI[Photo identification] -. one photo at a time .-> ST
```

## What works where

| Feature | Offline | Leaves the phone |
|---|---|---|
| Plants, spaces, tags, notes, photos, journal | Always | Nothing |
| Care plan, calendar, history, reminders | Always | Nothing |
| Bundled species profiles and search | Always | Nothing |
| Export and backup to a file | Always | Only where the user saves it |
| Weather | Uses the last forecast, marked with its age, and ignores it once too old | Rounded coordinates |
| Photo identification | No | The chosen photo, stripped of location data |
| Photo health check | On-device version only if one proves good enough | The chosen photo, if a cloud service is used |
| Sync | Changes wait in the database | Encrypted data |

## Local storage

| Option | State in December 2026 | Verdict |
|---|---|---|
| **Drift on SQLite** | [2.36.0, three weeks old, MIT](https://pub.dev/packages/drift). Typed queries, tested migrations | **Use.** Already used in Spendlight |
| ObjectBox | [5.3.2](https://pub.dev/packages/objectbox). Native library has separate terms | No |
| Isar | [Last stable release three years ago](https://pub.dev/packages/isar) | No |
| Hive | [Last stable release about four years ago](https://pub.dev/packages/hive) | No. Event Counter uses it, so do not copy that part |

**Photos** are files, not database blobs: a display copy of at most 2048 px on the long side and a thumbnail, named by photo ID. Location data is removed on import. The database holds the relative path, size and SHA-256. A clean-up job removes files without a row only after they are 30 days old.

**Encryption.** The live database and photos rely on the phone's app sandbox and device encryption. Backups are always encrypted unless the user picks a plain export. Encrypting the live database, as Spendlight does, adds a key that can be lost along with all data, and would protect little while photos stay as normal files. If this is wanted later, Drift [recommends SQLite3 Multiple Ciphers](https://drift.simonbinder.eu/platforms/encryption/). Android's automatic Google backup is turned off, so that no copy leaves the phone unasked.

## Backup and restore (MVP)

- One `.plantcare` file with the data as JSON and the photos, encrypted with XChaCha20-Poly1305. The key comes from the password through Argon2id (64 MiB, 3 passes). It is written and read in pieces of 1 MiB, so photos may be larger than the memory. Pieces cannot be changed, swapped, left out or cut off without notice. The layout stands in `lib/data/backup/sealed_file.dart` and `backups.dart`.
- Saved and opened through the system file picker. This already reaches Drive, iCloud Drive and similar without any of their code in the app.
- Restore checks the whole file in a temporary folder, tries the data in a database of its own, shows what is inside, then swaps in one step. The previous data is kept for 30 days.
- The app reminds the user when the last backup is old and much has changed. This can be turned off.
- **Plain export:** ZIP with CSV for plants, spaces and care history, plus photos. Documented and versioned.

## Later: automatic backup, then sync

Backup and sync are different things. A backup restores one phone; sync merges several. They are built separately.

| Option | Cost and licence | Verdict |
|---|---|---|
| WebDAV (Nextcloud and others) | Free, self-hosted | **First automatic backup** |
| Google Drive app folder | Free. [Hidden folder, cannot be shared](https://developers.google.com/workspace/drive/api/guides/appdata) | Second, only in the Play build |
| **PowerSync** | [SDK Apache-2.0](https://pub.dev/packages/powersync), self-hosting free, [cloud from $49 a month after the free tier](https://www.powersync.com/pricing). [Drift bridge](https://pub.dev/packages/drift_sqlite_async) at 0.3.1 | Best candidate for a household. Test before choosing |
| Supabase | [Free tier pauses after an idle week; $25 a month after](https://supabase.com/pricing) | A backend, not an offline sync engine |
| Firebase | [Photo storage needs the paid plan](https://firebase.google.com/pricing). | No |
| ElectricSQL | [Reads only; writes are yours to build](https://electric.ax/docs/guides/writes). [Dart client discontinued](https://pub.dev/packages/electricsql) | No |
| CRDT packages | [`drift_crdt`](https://pub.dev/packages/drift_crdt), small community | Watch only |

Running a server means cost, support and responsibility for other people's photos. It should start only when users ask for shared households, not before.

Never sync by copying a live database file. Two phones would silently overwrite each other.

## Built in from day one, so sync stays possible

- UUIDv7 primary keys made on the phone.
- `updated_at`, `device_id` and `deleted_at` on every editable row.
- Care history is append-only. A correction is a new entry that points at the old one.
- Plans are calculated and never stored as facts, so they can never conflict.
- Dates that belong to a day are stored as a day, not a moment. Travel must not move a watering.

## Conflict rules

| Data | Rule | Why |
|---|---|---|
| Care events, observations, measurements | Keep both, remove the same ID | Both really happened |
| Two people water the same plant within 12 hours | Keep both, count as one watering for planning, show it | Prevents a wrong interval being learned |
| Name, notes, space, rules | Latest change of each field group wins | Simple and predictable |
| Notes changed on both phones | Keep the loser as a copy in the history | Text is hard to recreate |
| Deleted here, edited there | The edit wins and the plant returns | Losing data is worse than an extra plant |
| Photos | Files never change, so keep both | No conflict possible |

Phone clocks can be wrong. Before sync is built, `updated_at` must move to a hybrid logical clock. The column can hold it without a new layout.

## Reminders

Reminders must work with no server, within the limits of both systems.

| Limit | Consequence |
|---|---|
| iOS allows [64 pending reminders](https://developer.apple.com/forums/thread/811171), without exception | One reminder per care round, not per plant |
| Android [exact alarms](https://support.google.com/googleplay/android-developer/answer/16558241?hl=en) are for alarm and calendar apps | Use inexact alarms. They [normally arrive within the hour](https://developer.android.com/develop/background-work/services/alarms), which is fine for plants |
| Android 13 and later needs [permission](https://developer.android.com/develop/ui/views/notifications/notification-permission) | Ask after the first plant is saved, with the reason |
| Some phone makers [stop background apps](https://dontkillmyapp.com/) | A "Do reminders work?" test in Settings, with steps for that brand |
| Background jobs run when the system likes | Never depend on them for a reminder |

The app plans 14 days ahead, as if nobody did anything until then, and one last reminder after that which asks to open the app. Otherwise a phone would fall silent without a word. It plans anew after every change. Android keeps the list in a small file and sets an alarm for the next one only. After a restart, an update, or a change of time, Android sets it again without the app.

## Tests this design must pass

- Every MVP flow in flight mode, from a fresh install.
- Upgrade from every published database version, with data.
- Power loss during restore, simulated by stopping at every step.
- Backup from Android restored on iOS, and the reverse.
- A damaged, cut or wrong-password backup changes nothing.
- 500 plants, 20,000 care events and 5,000 photos stay smooth.
